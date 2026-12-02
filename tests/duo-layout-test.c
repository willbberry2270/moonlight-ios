#include <assert.h>
#include <stdio.h>
#include "../Limelight/ViewControllers/DuoLayoutGeometry.h"

int main(void) {
    // The division may appear without any change in outer view dimensions.
    DuoLayout flat = DuoComputeLayout(700, 1000, 0, 0, 0, 0, -1, -1, 0);
    DuoLayout folded = DuoComputeLayout(700, 1000, 12, 24, 32, 16, 480, 520, 0);
    assert(!flat.laptop && folded.laptop);
    assert(folded.video.x == 12 && folded.video.width == 656);
    assert(folded.video.y + folded.video.height == 480);
    assert(folded.controls.y == 520);
    assert(folded.controls.y + folded.controls.height == 984);
    // Manual preview works flat, but small/landscape windows stay usable.
    assert(DuoComputeLayout(700, 1000, 0, 0, 0, 0, -1, -1, 1).laptop);
    assert(!DuoComputeLayout(1000, 700, 0, 0, 0, 0, 340, 360, 0).laptop);
    assert(!DuoComputeLayout(390, 550, 0, 40, 0, 34, -1, -1, 1).laptop);
    assert(!DuoComputeLayout(700, 1000, 0, 0, 0, 0, 480, 520, 2).laptop);
    assert(!DuoComputeLayout(700, 1000, 0, 0, 0, 0, 950, 980, 0).laptop);
    // Never crop, stretch, emit odd dimensions, or exceed the encoder cap.
    DuoResolution a = DuoResolutionForViewport(700, 480, 3);
    assert(a.width == 2100 && a.height == 1440);
    DuoResolution b = DuoResolutionForViewport(4000, 2500, 3);
    assert(b.width == 3840 && b.height == 2400);
    assert(DuoResolutionForViewport(0, 480, 3).width == 0);
    assert(DuoResolutionForViewport(NAN, 480, 3).width == 0);
    for (int w = 320; w < 1600; w += 17) {
        for (int h = 600; h < 2200; h += 31) {
            DuoResolution r = DuoResolutionForViewport(w, h, 3);
            assert(r.width % 2 == 0 && r.height % 2 == 0);
            assert(r.width <= 3840 && r.height <= 3840);
            assert(fabs((double)r.width / r.height - (double)w / h) < 0.01);
        }
    }
    puts("Duo layout and resolution tests passed");
}
