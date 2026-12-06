# ADR-005: Pure-Dart Image Preprocessing

## Status
Accepted

## Context

The proposal describes an image-preprocessing stage before Google ML Kit OCR and names OpenCV as an option. The mobile client needs a pipeline that can be called from Flutter and does not add a project-owned native C++ integration.

## Decision

Use the pure-Dart `image` package and run its synchronous image work through Flutter's `compute` mechanism. Current operations are resize, grayscale conversion, contrast adjustment, light Gaussian blur, horizontal-projection tilt estimation, optional rotation, and optional global binarization. Binarization defaults to off.

The implementation uses a simple contrast adjustment and an average-luminance threshold. It does not implement CLAHE or OpenCV. The repository currently uses the implementation in `lib/services/image_preprocessor.dart`.

## Reasons

- Dart code keeps the image-processing logic in the Flutter codebase and avoids adding an OpenCV native library build step.
- Running the work off the main UI isolate helps keep image loops from running directly in the screen build/event code.
- The pipeline is inspectable and its thresholds/options are in application source.

## Trade-offs and evidence limits

- Image preprocessing latency, memory use, and battery use on Android/iOS devices are **NOT MEASURED YET**.
- OCR accuracy with this pipeline versus OpenCV/CLAHE is **NOT MEASURED YET**.
- The formal requirements document mentions CLAHE and adaptive thresholding. Those exact methods are not present in this implementation; see `docs/requirements.md` FR-02 and the current code.
- Binarization is an optional simple average-luminance split, not Otsu/adaptive thresholding.
