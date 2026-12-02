#ifndef DuoLayoutGeometry_h
#define DuoLayoutGeometry_h

#include <math.h>

typedef struct { double x, y, width, height; } DuoRect;
typedef struct { DuoRect video, controls; int laptop; } DuoLayout;

// mode: 0 automatic, 1 laptop, 2 fullscreen. A negative hinge is unavailable.
static inline DuoLayout DuoComputeLayout(double width, double height,
                                         double left, double top, double right, double bottom,
                                         double hingeStart, double hingeEnd, int mode) {
    DuoLayout result = {{0, 0, width, height}, {0, 0, 0, 0}, 0};
    if (mode == 2 || height <= width || width < 320) return result;
    int hinge = hingeStart > top && hingeEnd >= hingeStart && hingeEnd < height - bottom;
    if (!hinge && mode == 0) return result;
    double upperEnd = hinge ? hingeStart : floor(height / 2) - 8;
    double lowerStart = hinge ? hingeEnd : floor(height / 2) + 8;
    double usableWidth = width - left - right;
    if (usableWidth < 300 || upperEnd - top < 120 || height - bottom - lowerStart < 240) return result;
    result.video = (DuoRect){left, top, usableWidth, upperEnd - top};
    result.controls = (DuoRect){left, lowerStart, usableWidth, height - bottom - lowerStart};
    result.laptop = 1;
    return result;
}

typedef struct { int width, height; } DuoResolution;

// Respect aspect ratio and encoder alignment. Keep H.264 dimensions under 4096.
static inline DuoResolution DuoResolutionForViewport(double width, double height, double scale) {
    if (!(width > 0 && height > 0 && scale > 0) ||
        !isfinite(width) || !isfinite(height) || !isfinite(scale)) return (DuoResolution){0, 0};
    double w = width * scale, h = height * scale;
    if (!isfinite(w) || !isfinite(h)) return (DuoResolution){0, 0};
    double factor = fmin(1.0, 3840.0 / fmax(w, h));
    w = floor(w * factor / 2) * 2;
    h = floor(h * factor / 2) * 2;
    if (w < 256 || h < 256) return (DuoResolution){0, 0};
    return (DuoResolution){(int)w, (int)h};
}
#endif
