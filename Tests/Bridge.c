// Exercise the generated C interface without Swift, AppKit or a Blood host.
#include "CursorFX.h"
#include <assert.h>
#include <math.h>
#include <stdlib.h>

static void check_initialization(void) {
    // Even spare output slots need valid enum tags. A trap is distinct from
    // a normal sizing request and is cleared by the next successful entry.
    cfx_Layout plan = {0};
    cfx_Frame frame = {0};
    cfx_Patch patch = {.feature = UINT32_MAX};
    assert(!cfx_v1_sample(&plan, &frame, NULL, 0, NULL, 0, NULL, 0, &patch, 1));
    assert(cfx_rt_last_trap_code() != 0);
    frame = (cfx_Frame){0};
    patch = (cfx_Patch){0};
    assert(!cfx_v1_sample(&plan, &frame, NULL, 0, NULL, 0, NULL, 0, &patch, 1));
    assert(cfx_rt_last_trap_code() == 0 && frame.counts.points > 0);
}

static void check_tall_pane(void) {
    // A tall pane exercises the native painter's growth path without pixels.
    cfx_Glitch effect = {.size = {6016, 3384}, .point = {300, 100},
                         .start = 3, .power = 1, .contents = true};
    double duration = 0;
    assert(cfx_v1_glitch_frame(&effect, 3, &duration) == 0);
    assert(cfx_rt_last_trap_code() == 0 && fabs(duration - 0.33) < 1e-12);
    cfx_Strip first = {.alpha = -1};
    size_t n = cfx_v1_glitch_sample(&effect, 3, &first, 1);
    assert(cfx_rt_last_trap_code() == 0 && n > 1024 && first.alpha == -1);
    cfx_Strip *strips = calloc(n, sizeof(*strips));
    assert(strips);
    assert(cfx_v1_glitch_sample(&effect, 3, strips, n) == n);
    assert(cfx_rt_last_trap_code() == 0 && strips[0].shift != 0);
    assert(cfx_v1_glitch_sample(&effect, 3 + duration, strips, n) == 0);
    assert(cfx_rt_last_trap_code() == 0);
    free(strips);
}

static void check_geometry(const cfx_Pose *pose) {
    cfx_Layout plan = {0};
    cfx_Frame frame = {0};
    cfx_v1_layout(pose, &plan);
    assert(cfx_rt_last_trap_code() == 0);

    // An empty slice is a valid request for the required capacities.
    cfx_Point first = {-123, -456};
    assert(!cfx_v1_sample(&plan, &frame, NULL, 0, &first, 1, NULL, 0, NULL, 0));
    assert(cfx_rt_last_trap_code() == 0 && first.x == -123 && first.y == -456);
    cfx_Counts n = frame.counts;
    assert(n.points > 1 && frame.region_count > 0 && frame.region_count <= 10);
    cfx_Point *points = calloc(n.points + 1, sizeof(*points));
    cfx_Section *spine = calloc(n.sections + 1, sizeof(*spine));
    cfx_Cup *cups = calloc(n.cups + 1, sizeof(*cups));
    cfx_Patch *patches = calloc(n.patches + 1, sizeof(*patches));
    assert(points && spine && cups && patches);
    // Even one short slice must leave every caller buffer untouched.
    points[0] = first;
    spine[0].radius = -1;
    cups[0].a = -2;
    patches[0].vertices.count = 999;
    assert(!cfx_v1_sample(&plan, &frame, spine, n.sections, points, n.points - 1,
                          cups, n.cups, patches, n.patches));
    assert(cfx_rt_last_trap_code() == 0);
    assert(points[0].x == first.x && spine[0].radius == -1);
    assert(cups[0].a == -2 && patches[0].vertices.count == 999);
    spine[0].radius = cups[0].a = 0;
    patches[0].vertices.count = 0;
    assert(cfx_v1_sample(&plan, &frame, spine, n.sections, points, n.points,
                         cups, n.cups, patches, n.patches));
    assert(cfx_rt_last_trap_code() == 0);
    assert(frame.counts.points == n.points && frame.counts.sections == n.sections);
    assert(frame.counts.cups == n.cups && frame.counts.patches == n.patches);
    for (size_t i = 0; i < n.points; ++i) {
        assert(isfinite(points[i].x) && isfinite(points[i].y));
    }
    for (size_t i = 0; i < n.patches; ++i) {
        cfx_Span v = patches[i].vertices;
        assert(v.count > 0 && v.first + v.count <= n.points);
    }
    assert(points[n.points].x == 0 && spine[n.sections].radius == 0);
    assert(cups[n.cups].a == 0 && patches[n.patches].vertices.count == 0);
    free(points);
    free(spine);
    free(cups);
    free(patches);
}

int main(void) {
    check_initialization();
    check_tall_pane();
    cfx_Defaults defaults = {0};
    cfx_v1_defaults(&defaults);
    assert(cfx_rt_last_trap_code() == 0 && defaults.scene.pose.motion.hide_when_idle);
    cfx_Target focus = {true, {3072, 1760}};
    cfx_Size display = {6144, 3456};
    cfx_Style styles[] = {cfx_Style_Tentacle, cfx_Style_Coral, cfx_Style_Octopus,
                          cfx_Style_CandyCane, cfx_Style_Whip};
    for (size_t i = 0; i < sizeof(styles) / sizeof(*styles); ++i) {
        cfx_Scene scene = defaults.scene;
        scene.pose.style = styles[i];
        scene.pose.motion.size = display;
        cfx_Events events = {0};
        for (int j = 0; j < 240; ++j) {
            cfx_v1_advance(&scene, 6 + j / 120.0, &focus, &events);
            assert(cfx_rt_last_trap_code() == 0 && !events.crack);
        }
        assert(scene.visible && scene.pose.motion.amount == 1);
        check_geometry(&scene.pose);
    }

    cfx_Flock flock = {0};
    cfx_FlockConfig config = defaults.flock;
    config.count = 3;
    config.cycle = 0;
    cfx_v1_flock_update(&flock, &config, &focus, &display, 3, 1.0 / 60);
    assert(cfx_rt_last_trap_code() == 0);
    assert(cfx_v1_flock_sample(&flock, NULL, 0) == 3);
    assert(cfx_rt_last_trap_code() == 0);
    cfx_BirdPose birds[3] = {0};
    assert(cfx_v1_flock_sample(&flock, birds, 2) == 3);
    assert(cfx_rt_last_trap_code() == 0 && birds[1].bird.id == 1 && !birds[2].bird.active);
    assert(cfx_v1_flock_sample(&flock, birds, 3) == 3);
    assert(cfx_rt_last_trap_code() == 0 && birds[2].bird.id == 2);
    return 0;
}
