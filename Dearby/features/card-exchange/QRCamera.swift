import AVFoundation
import Observation

/// 찍기의 카메라 하나(뒤 카메라 + QR 인식). 화면의 뷰가 다시 만들어져도 세션은 이것 하나뿐이고, 꾸리기 · 켜기 · 끄기는
/// 모두 한 직렬 큐에서 한다(뷰마다 세션과 큐를 새로 만들면 앞 세션의 끄기와 새 세션의 켜기가 겹쳐 새 세션이 켜지지 못한다).
/// * 세션의 실패(런타임 오류)와 끊김(다른 앱이 카메라를 씀 등)을 듣는다. 끊김이 풀리면 다시 켜고, 켜지 못했으면 `failed`가 된다
/// * 인식한 QR의 글은 `onScan`으로 메인에서 넘긴다. 같은 QR이 화면에 있는 동안 계속 부르므로 거르는 것은 부르는 쪽이 한다
@Observable
final class QRCamera: NSObject, @preconcurrency AVCaptureMetadataOutputObjectsDelegate {
  enum State: Equatable {
    /// 꺼져 있다(화면이 안 보이거나 받는 중)
    case idle
    case starting
    case running
    /// 시스템이 잠시 멈췄다(다른 앱이 카메라를 씀, 여러 앱 창 등). 풀리면 저절로 다시 켠다
    case interrupted
    /// 켜지 못했다. `retry()`로 다시 꾸려 켠다
    case failed
  }

  private(set) var state = State.idle
  @ObservationIgnored var onScan: ((String) -> Void)?
  /// 미리보기 층에 붙일 세션. 세션의 설정과 켜고 끄기는 `worker`의 큐에서만 한다
  @ObservationIgnored var session: AVCaptureSession { worker.session }

  @ObservationIgnored private let worker = QRCameraWorker()
  /// 화면에 붙어 있는 미리보기 뷰의 수. `List` 행이 다시 만들어지면 새 뷰가 붙은 뒤에 옛 뷰가 떨어질 수 있어 수로 센다
  @ObservationIgnored private var attached = 0
  /// 화면이 읽을 수 있는 상태다(보이고, 받는 중이 아니고, 앱이 앞에 있다)
  @ObservationIgnored private var requested = false
  /// 지금 켜 두려는 상태(붙은 뷰가 있고 화면이 바란다)
  @ObservationIgnored private var wanted = false
  @ObservationIgnored private var observers: [NSObjectProtocol] = []

  override init() {
    super.init()
    let center = NotificationCenter.default
    let session = worker.session
    observers = [
      center.addObserver(
        forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: .main
      ) { [weak self] note in
        let error = note.userInfo?[AVCaptureSessionErrorKey] as? AVError
        let code = error?.code
        MainActor.assumeIsolated { self?.runtimeError(code: code) }
      },
      center.addObserver(
        forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.interrupted() }
      },
      center.addObserver(
        forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.interruptionEnded() }
      },
    ]
  }

  /// 미리보기 뷰가 화면에 붙었다 · 떨어졌다
  func attach() {
    attached += 1
    apply()
  }

  func detach() {
    attached = max(0, attached - 1)
    apply()
  }

  /// 화면이 읽을 수 있을 때 켜고, 아니면 끈다. 같은 값을 거듭 불러도 된다
  func setRequested(_ on: Bool) {
    requested = on
    apply()
  }

  private func apply() {
    let on = requested && attached > 0
    scanLog("apply requested=\(requested) attached=\(attached) on=\(on) was=\(wanted)")
    guard on != wanted else { return }
    wanted = on
    if on {
      start()
    } else {
      state = .idle
      worker.stop()
    }
  }

  /// 켜지 못했을 때 "다시 시도"
  func retry() {
    guard wanted else { return }
    start()
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    guard wanted,
      let text = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue
    else { return }
    onScan?(text)
  }

  private func start() {
    state = .starting
    worker.start(delegate: self) { [weak self] running in
      guard let self, self.wanted else { return }
      // 켜는 사이에 끊겼으면 끊김이 풀릴 때 다시 켠다
      if self.state == .starting { self.state = running ? .running : .failed }
    }
  }

  private func runtimeError(code: AVError.Code?) {
    scanLog("runtime error code=\(String(describing: code?.rawValue))")
    guard wanted else { return }
    // 미디어 서비스가 다시 시작됐으면 한 번 다시 켠다(Apple 예제와 같다). 그 밖에는 "다시 시도"를 보인다
    if code == .mediaServicesWereReset {
      start()
    } else {
      state = .failed
    }
  }

  private func interrupted() {
    scanLog("interrupted")
    guard wanted else { return }
    state = .interrupted
  }

  private func interruptionEnded() {
    scanLog("interruption ended")
    guard wanted else { return }
    start()
  }
}

/// 캡처 세션과 그것을 꾸리고 켜고 끄는 직렬 큐. `startRunning`은 오래 걸려 메인 스레드에서 부르지 않는다.
/// 세션은 이 큐에서만 만진다(미리보기 층에 붙이는 것은 메인에서 해도 된다)
nonisolated private final class QRCameraWorker: @unchecked Sendable {
  let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "io.wid.dearby.qr-camera")
  /// 입력 · 출력을 다 붙였다(실패했으면 다음 켜기에서 다시 꾸린다)
  private var isConfigured = false

  /// 켜고 결과(켜져 있는지)를 메인에서 넘긴다
  func start(
    delegate: AVCaptureMetadataOutputObjectsDelegate & Sendable,
    done: @escaping @MainActor @Sendable (Bool) -> Void
  ) {
    queue.async { [self] in
      if !isConfigured { isConfigured = configure(delegate: delegate) }
      if isConfigured, !session.isRunning { session.startRunning() }
      let running = isConfigured && session.isRunning
      scanLog("start configured=\(isConfigured) running=\(running)")
      DispatchQueue.main.async { done(running) }
    }
  }

  func stop() {
    queue.async { [self] in
      if session.isRunning { session.stopRunning() }
      scanLog("stop running=\(session.isRunning)")
    }
  }

  private func configure(delegate: AVCaptureMetadataOutputObjectsDelegate) -> Bool {
    session.beginConfiguration()
    defer { session.commitConfiguration() }
    session.inputs.forEach(session.removeInput)
    session.outputs.forEach(session.removeOutput)
    guard let device = AVCaptureDevice.default(for: .video) else {
      scanLog("no video device")
      return false
    }
    let input: AVCaptureDeviceInput
    do {
      input = try AVCaptureDeviceInput(device: device)
    } catch {
      scanLog("input error \(error)")
      return false
    }
    let output = AVCaptureMetadataOutput()
    guard session.canAddInput(input), session.canAddOutput(output) else {
      scanLog("cannot add input/output")
      return false
    }
    session.addInput(input)
    session.addOutput(output)
    output.setMetadataObjectsDelegate(delegate, queue: .main)
    // 종류는 출력을 세션에 더한 뒤에만 고를 수 있다
    guard output.availableMetadataObjectTypes.contains(.qr) else {
      scanLog("qr not available")
      return false
    }
    output.metadataObjectTypes = [.qr]
    #if DEBUG
      // 진단: 프레임이 오는지와 밝기(검은 면이 어두워서인지, 그리지 못해서인지 가른다)
      let probe = AVCaptureVideoDataOutput()
      probe.alwaysDiscardsLateVideoFrames = true
      probe.videoSettings = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
      ]
      if session.canAddOutput(probe) {
        session.addOutput(probe)
        probe.setSampleBufferDelegate(frameProbe, queue: probeQueue)
      }
      scanLog(
        "configured device=\(device.localizedName) format=\(device.activeFormat.formatDescription.dimensions)"
      )
    #endif
    return true
  }

  #if DEBUG
    private let frameProbe = QRFrameProbe()
    private let probeQueue = DispatchQueue(label: "io.wid.dearby.qr-camera.probe")
  #endif
}

#if DEBUG
  /// 진단(Debug 전용): 2초마다 받은 프레임 수, 가운데 밝기(0~255), 감도와 노출 차이를 찍는다.
  /// 밝기가 0이고 감도가 끝까지 올라 노출 차이가 크게 음수면 정말 어두운 것이고(렌즈가 가려짐), 프레임 수가 늘지 않으면 세션이 멈춘 것이다
  nonisolated private final class QRFrameProbe: NSObject,
    AVCaptureVideoDataOutputSampleBufferDelegate,
    @unchecked Sendable
  {
    private var frames = 0
    private var last = Date.distantPast

    func captureOutput(
      _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
      from connection: AVCaptureConnection
    ) {
      frames += 1
      guard Date.now.timeIntervalSince(last) >= 2,
        let buffer = CMSampleBufferGetImageBuffer(sampleBuffer)
      else { return }
      last = .now
      CVPixelBufferLockBaseAddress(buffer, .readOnly)
      defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
      var luma = -1
      if let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) {
        let width = CVPixelBufferGetWidthOfPlane(buffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(buffer, 0)
        let row = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        var sum = 0
        var count = 0
        for y in stride(from: height / 4, to: height * 3 / 4, by: 16) {
          for x in stride(from: width / 4, to: width * 3 / 4, by: 16) {
            sum += Int(bytes[y * row + x])
            count += 1
          }
        }
        luma = count > 0 ? sum / count : -1
      }
      let device = (connection.inputPorts.first?.input as? AVCaptureDeviceInput)?.device
      let exposure = device.map {
        "iso=\(Int($0.iso))/\(Int($0.activeFormat.maxISO)) offset=\($0.exposureTargetOffset)"
      }
      scanLog("frames=\(frames) luma=\(luma) \(exposure ?? "")")
    }
  }
#endif

/// 찍기 카메라의 진단 줄(Debug에서만 콘솔에 찍는다)
nonisolated func scanLog(_ message: @autoclosure () -> String) {
  #if DEBUG
    // print는 콘솔이 파이프면 버퍼에 쌓여 늦게 나온다. 표준 오류는 버퍼가 없다
    FileHandle.standardError.write(Data("[scan] \(message())\n".utf8))
  #endif
}
