// Regression: unrelated source/target bone roll and a pelvis whose spine is a sibling branch.
#include "../src/pose_core.hpp"
#include <cstdio>
#include <string>
using namespace vip;

static Q axis_rotation(V3 axis, float angle)
{
    axis = norm(axis);
    const float s = std::sin(angle / 2);
    return {axis.x * s, axis.y * s, axis.z * s, std::cos(angle / 2)};
}

int main(int argc, char**)
{
    const char* names[] = {"SKEL_ROOT", "SKEL_Pelvis", "SKEL_Spine_Root", "SKEL_Spine0", "SKEL_Head",
                           "SKEL_L_UpperArm", "SKEL_L_Hand", "SKEL_R_UpperArm", "SKEL_R_Hand",
                           "SKEL_L_Thigh", "SKEL_L_Foot", "SKEL_R_Thigh", "SKEL_R_Foot"};
    const int parents[] = {-1, 0, 0, 2, 3, 3, 5, 3, 7, 1, 9, 1, 11};
    const V3 positions[] = {{0, 0, 0}, {0, 0, 1}, {0, 0, 1}, {0, 0, 1.1f}, {0, 0, 1.7f},
                            {-0.2f, 0, 1.5f}, {-0.7f, 0, 1.5f}, {0.2f, 0, 1.5f}, {0.7f, 0, 1.5f},
                            {-0.1f, 0, 0.95f}, {-0.1f, 0, 0.1f}, {0.1f, 0, 0.95f}, {0.1f, 0, 0.1f}};
    const int children[] = {-1, 3, 3, 4, -1, 6, -1, 8, -1, 10, -1, 12, -1};
    int failures = 0;
    for (int convention = 0; convention < 4; ++convention) {
        Skeleton skeleton;
        std::vector<Q> bind_world(13), expected_reference(13);
        skeleton.parent.assign(parents, parents + 13);
        skeleton.bind_rot.resize(13); skeleton.bind_pos.resize(13);
        Clip clip;
        clip.version = 3; clip.flags = kClipMetres | (argc > 1 ? 0u : kClipAnatomicalFrame);
        clip.frames = 1; clip.loop = false;
        clip.data.assign(3 + 12 * 4, 0);
        for (int b = 0; b < 13; ++b) {
            V3 direction{0, 0, 1};
            if (children[b] >= 0) direction = positions[children[b]] - positions[b];
            else if (parents[b] >= 0) direction = positions[b] - positions[parents[b]];
            if (len(direction) < 1e-5f) direction = {0, 0, 1};
            expected_reference[b] = anatomical_frame(direction, {0, 1, 0}, {0, 0, 1});
            // Different longitudinal axis, plus arbitrary roll: direction-only fixes cannot recover it.
            bind_world[b] = qnorm(mul(expected_reference[b], axis_rotation({1, 0, 0}, 0.53f * b)));
            if (convention & 1) bind_world[b] = mul(bind_world[b], axis_rotation({0, 0, 1}, 1.5707963f));
            if (convention & 2) bind_world[b] = mul(bind_world[b], axis_rotation({0, 1, 0}, 3.14159265f));
            const int p = parents[b];
            skeleton.bind_rot[b] = p < 0 ? bind_world[b] : mul(conj(bind_world[p]), bind_world[b]);
            skeleton.bind_pos[b] = p < 0 ? positions[b] : rotate(conj(bind_world[p]), positions[b] - positions[p]);
            if (b == 0) continue;
            Entry entry;
            entry.tag = joaat(names[b]); entry.parent_entry = p > 0 ? p - 1 : -1;
            entry.child_entry = children[b] > 0 ? children[b] - 1 : -1;
            entry.flags = kAlignAxis | (b == 1 ? kPelvis : 0); entry.dir = {1, 0, 0};
            clip.entries.push_back(entry); skeleton.entry_bone.push_back(b);
            Q sample = expected_reference[b];
            if (b == 5 || b == 6) sample = anatomical_frame({-0.6f, 0, -0.8f}, {0, 1, 0}, {0, 0, 1});
            if (b == 7 || b == 8) sample = anatomical_frame({0.6f, 0, -0.8f}, {0, 1, 0}, {0, 0, 1});
            const size_t offset = 3 + static_cast<size_t>(b - 1) * 4;
            clip.data[offset] = sample.x; clip.data[offset + 1] = sample.y;
            clip.data[offset + 2] = sample.z; clip.data[offset + 3] = sample.w;
        }
        Retarget retarget;
        if (!retarget.prepare(clip, skeleton)) { std::puts("prepare failed"); return 1; }
        std::vector<Q> output; std::vector<V3> output_positions;
        retarget.evaluate(clip, skeleton, 0, output, output_positions);
        float worst = 0;
        for (int b = 1; b < 13; ++b) {
            const size_t off = 3 + static_cast<size_t>(b - 1) * 4;
            const Q sample{clip.data[off], clip.data[off + 1], clip.data[off + 2], clip.data[off + 3]};
            const Q expected = mul(sample, mul(conj(expected_reference[b]), bind_world[b]));
            const float cosine = std::fmin(1.0f, std::fabs(qdot(qnorm(expected), retarget.world[b])));
            const float error = 2 * std::acos(cosine) * 57.29578f;
            worst = std::fmax(worst, error);
        }
        std::printf("anatomical convention %d: worst full rotation %.3f degrees: %s\n", convention, worst,
                    worst < 0.1f ? "PASS" : "FAIL");
        failures += worst >= 0.1f;
        // A neutral source torso must keep the target's full bind rotation, including its
        // own spine curvature and arbitrary roll, even when source and target differ.
        if (argc == 1) {
            for (int b : {2, 3}) {
                clip.entries[b - 1].flags |= kBindDelta;
                const size_t offset = 3 + static_cast<size_t>(b - 1) * 4;
                clip.data[offset] = clip.data[offset + 1] = clip.data[offset + 2] = 0;
                clip.data[offset + 3] = 1;
            }
            Retarget neutral;
            if (!neutral.prepare(clip, skeleton)) return 1;
            neutral.evaluate(clip, skeleton, 0, output, output_positions);
            for (int b : {2, 3}) {
                const float cosine = std::fmin(1.0f, std::fabs(qdot(neutral.world[b], bind_world[b])));
                if (2 * std::acos(cosine) * 57.29578f >= 0.1f) ++failures;
            }
        }
    }
    return failures ? 1 : 0;
}
