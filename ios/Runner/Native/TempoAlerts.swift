import AVFoundation
import Flutter
import UIKit
import UserNotifications

final class TempoAlerts: NSObject, UNUserNotificationCenterDelegate, AVSpeechSynthesizerDelegate {
  static let shared = TempoAlerts()
  private let center = UNUserNotificationCenter.current()
  private var lastPost: [String: TimeInterval] = [:]
  private var speaker: AVSpeechSynthesizer?
  private var completion: FlutterResult?

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound])
  }

  func settings(_ callback: @escaping ([String: Bool]) -> Void) {
    center.getNotificationSettings { options in
      DispatchQueue.main.async {
        callback([
          "notifications": options.authorizationStatus == .authorized
            && options.alertSetting == .enabled,
          "sound": options.soundSetting == .enabled,
          "lockScreen": options.lockScreenSetting == .enabled,
          "banners": options.alertStyle != .none,
        ])
      }
    }
  }

  func request(_ result: @escaping FlutterResult) {
    center.requestAuthorization(options: [.alert, .sound]) { granted, error in
      DispatchQueue.main.async { result(granted && error == nil) }
    }
  }

  func post(_ args: [String: Any]?, result: @escaping FlutterResult) {
    let now = ProcessInfo.processInfo.systemUptime
    guard let kind = args?["kind"] as? String, kind.count <= 40,
      let body = args?["text"] as? String, !body.isEmpty,
      now - (lastPost[kind] ?? -100) > 5
    else {
      result(false)
      return
    }
    lastPost[kind] = now
    settings { options in
      guard options["notifications"] == true, ProcessInfo.processInfo.systemUptime - now < 2 else {
        result(false)
        return
      }
      let content = UNMutableNotificationContent()
      content.title = "Tempo"
      content.body = body
      if options["sound"] == true { content.sound = .default }
      let request = UNNotificationRequest(
        identifier: "tempo.\(kind)", content: content, trigger: nil)
      self.center.add(request) { error in DispatchQueue.main.async { result(error == nil) } }
    }
  }

  // Explicit foreground test only. Drive alerts use the system notification path.
  func testSpeech(_ text: String?, result: @escaping FlutterResult) {
    let session = AVAudioSession.sharedInstance()
    let language = Bundle.main.preferredLocalizations.first == "sl" ? "sl-SI" : "en-US"
    guard let text, !text.isEmpty, text.count < 150, speaker == nil,
      !session.isOtherAudioPlaying, !session.secondaryAudioShouldBeSilencedHint,
      let voice = AVSpeechSynthesisVoice(language: language)
    else {
      result(false)
      return
    }
    do {
      try session.setCategory(.playback, mode: .voicePrompt, options: [.mixWithOthers])
      try session.setActive(true)
    } catch {
      result(false)
      return
    }
    completion = result
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = voice
    let synth = AVSpeechSynthesizer()
    speaker = synth
    synth.delegate = self
    NotificationCenter.default.addObserver(
      self, selector: #selector(cancelSpeech), name: AVAudioSession.interruptionNotification,
      object: session)
    NotificationCenter.default.addObserver(
      self, selector: #selector(cancelSpeech), name: UIApplication.willResignActiveNotification,
      object: nil)
    synth.speak(utterance)
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak synth] in
      if let synth, self.speaker === synth { self.cancelSpeech() }
    }
  }

  @objc func cancelSpeech() {
    if Thread.isMainThread {
      finish(false)
    } else {
      DispatchQueue.main.async { self.finish(false) }
    }
  }

  private func finish(_ success: Bool) {
    guard let synth = speaker else { return }
    speaker = nil
    NotificationCenter.default.removeObserver(self)
    synth.delegate = nil
    if !success { synth.stopSpeaking(at: .immediate) }
    let callback = completion
    completion = nil
    do {
      try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      callback?(success)
    } catch { callback?(false) }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance)
  {
    DispatchQueue.main.async {
      if self.speaker === synthesizer { self.finish(true) }
    }
  }
}
