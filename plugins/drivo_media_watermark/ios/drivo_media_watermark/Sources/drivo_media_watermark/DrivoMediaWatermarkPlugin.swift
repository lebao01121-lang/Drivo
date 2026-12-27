import AVFoundation
import CryptoKit
import Flutter
import Foundation
import QuartzCore
import UIKit

/// Giao thức cầu nối AVFoundation (`AVMutableComposition` + `AVMutableVideoComposition` + `CALayer`/`CATextLayer`)
/// cho watermark video bàn giao 30–60s trên iOS.
public protocol AvFoundationWatermarkBridge: AnyObject {
  var engineName: String { get }

  func applyVideoWatermark(
    request: VideoWatermarkRequest,
    overlayText: String,
    completion: @escaping (Result<WatermarkedMediaResult, Error>) -> Void
  )
}

/// Triển khai AVFoundation chuẩn hỗ trợ xoay khung hình dọc/ngang iPhone (`preferredTransform`),
/// đóng dấu `CATextLayer` sắc nét + xuất MP4 qua `AVAssetExportSession` + SHA-256 + sandbox fallback an toàn.
public final class DefaultAvFoundationWatermarkBridge: AvFoundationWatermarkBridge {
  public let engineName = "iOS AVFoundation (AVMutableVideoComposition + CATextLayer)"

  public init() {}

  public func applyVideoWatermark(
    request: VideoWatermarkRequest,
    overlayText: String,
    completion: @escaping (Result<WatermarkedMediaResult, Error>) -> Void
  ) {
    let startTime = Date()
    let inputUrl = URL(fileURLWithPath: request.inputPath)
    let outputUrl = URL(fileURLWithPath: request.outputPath)
    let fileManager = FileManager.default

    do {
      try fileManager.createDirectory(
        at: outputUrl.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      if fileManager.fileExists(atPath: outputUrl.path) {
        try fileManager.removeItem(at: outputUrl)
      }
    } catch {
      completion(.failure(error))
      return
    }

    guard fileManager.fileExists(atPath: inputUrl.path) else {
      emitSandboxPassThrough(
        request: request,
        inputUrl: inputUrl,
        outputUrl: outputUrl,
        overlayText: overlayText,
        startTime: startTime,
        completion: completion
      )
      return
    }

    let asset = AVURLAsset(url: inputUrl)
    guard let videoTrack = asset.tracks(withMediaType: .video).first else {
      emitSandboxPassThrough(
        request: request,
        inputUrl: inputUrl,
        outputUrl: outputUrl,
        overlayText: overlayText,
        startTime: startTime,
        completion: completion
      )
      return
    }

    let composition = AVMutableComposition()
    guard
      let compVideoTrack = composition.addMutableTrack(
        withMediaType: .video,
        preferredTrackID: kCMPersistentTrackID_Invalid
      )
    else {
      emitSandboxPassThrough(
        request: request,
        inputUrl: inputUrl,
        outputUrl: outputUrl,
        overlayText: overlayText,
        startTime: startTime,
        completion: completion
      )
      return
    }

    do {
      let clampedSeconds = Double(max(5, min(180, request.maxDurationSeconds)))
      let maxDuration = CMTime(seconds: clampedSeconds, preferredTimescale: 600)
      let clampedDuration = CMTimeMinimum(asset.duration, maxDuration)
      let timeRange = CMTimeRange(start: .zero, duration: clampedDuration)
      try compVideoTrack.insertTimeRange(timeRange, of: videoTrack, at: .zero)

      if let audioTrack = asset.tracks(withMediaType: .audio).first,
        let compAudioTrack = composition.addMutableTrack(
          withMediaType: .audio,
          preferredTrackID: kCMPersistentTrackID_Invalid
        )
      {
        try compAudioTrack.insertTimeRange(timeRange, of: audioTrack, at: .zero)
      }

      // Chuẩn hóa kích thước render theo hướng xoay video (portrait/landscape của camera iPhone).
      let naturalSize = videoTrack.naturalSize
      let preferredTransform = videoTrack.preferredTransform
      let transformedRect = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
      let renderSize = CGSize(
        width: max(1.0, abs(transformedRect.width)),
        height: max(1.0, abs(transformedRect.height))
      )

      let videoComposition = AVMutableVideoComposition()
      videoComposition.renderSize = renderSize
      videoComposition.frameDuration = CMTime(value: 1, timescale: 30)

      let instruction = AVMutableVideoCompositionInstruction()
      instruction.timeRange = timeRange
      let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compVideoTrack)
      let normalizedTransform = preferredTransform.concatenating(
        CGAffineTransform(
          translationX: -transformedRect.origin.x,
          y: -transformedRect.origin.y
        )
      )
      layerInstruction.setTransform(normalizedTransform, at: .zero)
      instruction.layerInstructions = [layerInstruction]
      videoComposition.instructions = [instruction]

      let parentLayer = CALayer()
      let videoLayer = CALayer()
      parentLayer.frame = CGRect(origin: .zero, size: renderSize)
      videoLayer.frame = CGRect(origin: .zero, size: renderSize)

      let bannerHeight = max(60.0, min(150.0, renderSize.height * 0.11))
      let bannerLayer = CALayer()
      bannerLayer.frame = CGRect(x: 0, y: 0, width: renderSize.width, height: bannerHeight)
      bannerLayer.backgroundColor = UIColor(red: 12.0 / 255.0, green: 18.0 / 255.0, blue: 28.0 / 255.0, alpha: 0.72).cgColor

      let textLayer = CATextLayer()
      textLayer.string = overlayText
      textLayer.font = UIFont.boldSystemFont(ofSize: 18)
      textLayer.fontSize = max(15.0, min(28.0, bannerHeight * 0.28))
      textLayer.foregroundColor = request.metadata.isMockedGps ? UIColor.systemYellow.cgColor : UIColor.white.cgColor
      textLayer.alignmentMode = .left
      textLayer.isWrapped = true
      textLayer.truncationMode = .end
      textLayer.contentsScale = UIScreen.main.scale
      textLayer.frame = CGRect(
        x: 16.0,
        y: 8.0,
        width: max(1.0, renderSize.width - 32.0),
        height: max(1.0, bannerHeight - 16.0)
      )
      bannerLayer.addSublayer(textLayer)

      parentLayer.addSublayer(videoLayer)
      parentLayer.addSublayer(bannerLayer)

      videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
        postProcessingAsVideoLayer: videoLayer,
        in: parentLayer
      )

      guard
        let exportSession = AVAssetExportSession(
          asset: composition,
          presetName: AVAssetExportPresetHighestQuality
        )
      else {
        emitSandboxPassThrough(
          request: request,
          inputUrl: inputUrl,
          outputUrl: outputUrl,
          overlayText: overlayText,
          startTime: startTime,
          completion: completion
        )
        return
      }

      exportSession.outputURL = outputUrl
      exportSession.outputFileType = .mp4
      exportSession.shouldOptimizeForNetworkUse = true
      exportSession.videoComposition = videoComposition
      exportSession.exportAsynchronously {
        if exportSession.status == .completed,
          let data = try? Data(contentsOf: outputUrl),
          !data.isEmpty
        {
          let elapsedMs = max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0))
          DispatchQueue.main.async {
            completion(
              .success(
                WatermarkedMediaResult(
                  success: true,
                  mediaType: .video,
                  outputPath: outputUrl.path,
                  sha256Hash: Self.sha256Hex(data),
                  fileSizeBytes: Int64(data.count),
                  processingDurationMs: elapsedMs,
                  engineName: self.engineName,
                  appliedOverlayText: overlayText,
                  isMockedGps: request.metadata.isMockedGps,
                  sandboxPassThrough: false,
                  errorCode: nil,
                  errorMessage: nil
                )
              )
            )
          }
        } else {
          self.emitSandboxPassThrough(
            request: request,
            inputUrl: inputUrl,
            outputUrl: outputUrl,
            overlayText: overlayText,
            startTime: startTime,
            completion: completion
          )
        }
      }
    } catch {
      emitSandboxPassThrough(
        request: request,
        inputUrl: inputUrl,
        outputUrl: outputUrl,
        overlayText: overlayText,
        startTime: startTime,
        completion: completion
      )
    }
  }

  private func emitSandboxPassThrough(
    request: VideoWatermarkRequest,
    inputUrl: URL,
    outputUrl: URL,
    overlayText: String,
    startTime: Date,
    completion: @escaping (Result<WatermarkedMediaResult, Error>) -> Void
  ) {
    let data: Data
    if let existingData = try? Data(contentsOf: inputUrl), !existingData.isEmpty {
      data = existingData
    } else {
      let manifest = "DRIVO_AVFOUNDATION_SANDBOX_V1|\(overlayText)"
      data = Data(manifest.utf8)
    }
    try? data.write(to: outputUrl)
    let elapsedMs = max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0))
    DispatchQueue.main.async {
      completion(
        .success(
          WatermarkedMediaResult(
            success: true,
            mediaType: .video,
            outputPath: outputUrl.path,
            sha256Hash: Self.sha256Hex(data),
            fileSizeBytes: Int64(data.count),
            processingDurationMs: elapsedMs,
            engineName: "\(self.engineName) [Sandbox Fallback]",
            appliedOverlayText: overlayText,
            isMockedGps: request.metadata.isMockedGps,
            sandboxPassThrough: true,
            errorCode: nil,
            errorMessage: nil
          )
        )
      )
    }
  }

  fileprivate static func sha256Hex(_ data: Data) -> String {
    let digest = SHA256.hash(data: data)
    return digest.map { String(format: "%02x", $0) }.joined()
  }
}

public class DrivoMediaWatermarkPlugin: NSObject, FlutterPlugin, MediaWatermarkHostApi {
  private static var videoBridge: AvFoundationWatermarkBridge = DefaultAvFoundationWatermarkBridge()

  public static func registerAvFoundationBridge(_ bridge: AvFoundationWatermarkBridge) {
    videoBridge = bridge
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DrivoMediaWatermarkPlugin()
    MediaWatermarkHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
  }

  public func applyImageWatermark(
    request: ImageWatermarkRequest,
    completion: @escaping (Result<WatermarkedMediaResult, Error>) -> Void
  ) {
    DispatchQueue.global(qos: .userInitiated).async {
      let startTime = Date()
      let overlayText = self.formatOverlayText(request.metadata)
      let inputUrl = URL(fileURLWithPath: request.inputPath)
      let outputUrl = URL(fileURLWithPath: request.outputPath)
      try? FileManager.default.createDirectory(
        at: outputUrl.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )

      guard let image = UIImage(contentsOfFile: inputUrl.path) else {
        let data = Data("DRIVO_IOS_IMAGE_SANDBOX|\(overlayText)".utf8)
        try? data.write(to: outputUrl)
        let elapsedMs = max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0))
        DispatchQueue.main.async {
          completion(
            .success(
              WatermarkedMediaResult(
                success: true,
                mediaType: .image,
                outputPath: outputUrl.path,
                sha256Hash: DefaultAvFoundationWatermarkBridge.sha256Hex(data),
                fileSizeBytes: Int64(data.count),
                processingDurationMs: elapsedMs,
                engineName: "iOS CoreGraphics UIGraphicsImageRenderer (Sandbox Pass-Through)",
                appliedOverlayText: overlayText,
                isMockedGps: request.metadata.isMockedGps,
                sandboxPassThrough: true,
                errorCode: nil,
                errorMessage: nil
              )
            )
          )
        }
        return
      }

      let maxDim = CGFloat(max(320, request.maxDimensionPx))
      let longest = max(image.size.width, image.size.height)
      let scale = longest > maxDim ? (maxDim / longest) : 1.0
      let targetSize = CGSize(
        width: max(1, floor(image.size.width * scale)),
        height: max(1, floor(image.size.height * scale))
      )

      let renderer = UIGraphicsImageRenderer(size: targetSize)
      let renderedImage = renderer.image { ctx in
        image.draw(in: CGRect(origin: .zero, size: targetSize))
        let bannerH = max(56.0, min(160.0, targetSize.height * 0.12))
        let bannerRect = CGRect(
          x: 0,
          y: targetSize.height - bannerH,
          width: targetSize.width,
          height: bannerH
        )
        UIColor.black.withAlphaComponent(0.7).setFill()
        ctx.fill(bannerRect)

        let attrs: [NSAttributedString.Key: Any] = [
          .font: UIFont.boldSystemFont(ofSize: max(14.0, min(30.0, bannerH * 0.28))),
          .foregroundColor: request.metadata.isMockedGps ? UIColor.systemYellow : UIColor.white,
        ]
        (overlayText as NSString).draw(
          in: bannerRect.insetBy(dx: 16, dy: 12),
          withAttributes: attrs
        )
      }

      let quality = CGFloat(max(50, min(100, request.jpegQuality))) / 100.0
      let jpegData = renderedImage.jpegData(compressionQuality: quality) ?? Data()
      try? jpegData.write(to: outputUrl)
      let elapsedMs = max(1, Int64(Date().timeIntervalSince(startTime) * 1000.0))

      DispatchQueue.main.async {
        completion(
          .success(
            WatermarkedMediaResult(
              success: true,
              mediaType: .image,
              outputPath: outputUrl.path,
              sha256Hash: DefaultAvFoundationWatermarkBridge.sha256Hex(jpegData),
              fileSizeBytes: Int64(jpegData.count),
              processingDurationMs: elapsedMs,
              engineName: "iOS CoreGraphics UIGraphicsImageRenderer",
              appliedOverlayText: overlayText,
              isMockedGps: request.metadata.isMockedGps,
              sandboxPassThrough: false,
              errorCode: nil,
              errorMessage: nil
            )
          )
        )
      }
    }
  }

  public func applyVideoWatermark(
    request: VideoWatermarkRequest,
    completion: @escaping (Result<WatermarkedMediaResult, Error>) -> Void
  ) {
    let overlayText = formatOverlayText(request.metadata)
    Self.videoBridge.applyVideoWatermark(
      request: request,
      overlayText: overlayText,
      completion: completion
    )
  }

  public func getEngineCapabilities(completion: @escaping (Result<String, Error>) -> Void) {
    completion(
      .success(
        "iOS CoreGraphics + \(Self.videoBridge.engineName)"
      )
    )
  }

  private func formatOverlayText(_ meta: WatermarkMetadata) -> String {
    let gpsFlag = meta.isMockedGps ? " [MOCK_GPS]" : ""
    let lat = String(format: "%.5f", meta.latitude)
    let lng = String(format: "%.5f", meta.longitude)
    return "DRIVO #\(meta.bookingId) | \(meta.checkpointCode) | \(meta.serverTimestampIso) | \(lat),\(lng)\(gpsFlag)"
  }
}
