const std = @import("std");

const full_neighbor_count = 4;
const NeighborList = std.ArrayList(u32);
const WiringMap = std.AutoHashMapUnmanaged(u32, NeighborList);
const RemovedLights = std.AutoHashMapUnmanaged(u32, void);

const Point = struct { x: i32, y: i32 };
const DistanceMap = std.AutoHashMapUnmanaged(u32, u32);

fn addConnection(allocator: std.mem.Allocator, wiring: *WiringMap, from_light: u32, to_light: u32) !void {
    const entry = try wiring.getOrPut(allocator, from_light);
    if (!entry.found_existing) entry.value_ptr.* = .empty;

    const already_connected = std.mem.indexOfScalar(u32, entry.value_ptr.items, to_light) != null;
    if (!already_connected) {
        try entry.value_ptr.append(allocator, to_light);
    }
}

fn parseWiringManual(gpa: std.mem.Allocator, manual_text: []const u8) !WiringMap {
    var wiring: WiringMap = .empty;
    var manual_lines = std.mem.tokenizeAny(u8, manual_text, "\r\n");

    while (manual_lines.next()) |manual_line| {
        const dash_index = std.mem.indexOfScalar(u8, manual_line, '-') orelse return error.MissingDash;

        const source_light = try std.fmt.parseInt(u32, manual_line[0..dash_index], 10);
        const targets_text = manual_line[dash_index + 1 ..];

        var target_texts = std.mem.splitScalar(u8, targets_text, ',');
        while (target_texts.next()) |target_text| {
            const target_light = try std.fmt.parseInt(u32, target_text, 10);

            try addConnection(gpa, &wiring, source_light, target_light);
            try addConnection(gpa, &wiring, target_light, source_light);
        }
    }
    return wiring;
}

fn findMiddleLight(gpa: std.mem.Allocator, wiring: *const WiringMap) !u32 {
    var degree_counts: [8]usize = @splat(0);
    var degree_iterator = wiring.iterator();
    while (degree_iterator.next()) |entry| {
        const degree = @min(entry.value_ptr.items.len, degree_counts.len - 1);
        degree_counts[degree] += 1;
    }
    //std.debug.print("lights by neighbor count: {any}\n", .{degree_counts});

    var removed_lights: RemovedLights = .empty;
    var outer_ring_lights: std.ArrayList(u32) = .empty;
    var remaining_light_count: usize = wiring.count();

    while (remaining_light_count > 1) {
        outer_ring_lights.clearRetainingCapacity();

        var wiring_iterator = wiring.iterator();
        while (wiring_iterator.next()) |entry| {
            const light = entry.key_ptr.*;
            if (removed_lights.contains(light)) continue;

            var live_neighbor_count: usize = 0;
            for (entry.value_ptr.items) |neighbor| {
                if (!removed_lights.contains(neighbor)) live_neighbor_count += 1;
            }

            if (live_neighbor_count < full_neighbor_count) {
                try outer_ring_lights.append(gpa, light);
            }
        }

        if (outer_ring_lights.items.len == 0) return error.NotASquareGrid;
        for (outer_ring_lights.items) |ring_light| {
            try removed_lights.put(gpa, ring_light, {});
        }
        remaining_light_count -= outer_ring_lights.items.len;
    }

    if (remaining_light_count == 0) return error.NoSingleMiddleLight;
    var wiring_iterator = wiring.iterator();
    while (wiring_iterator.next()) |entry| {
        if (!removed_lights.contains(entry.key_ptr.*)) return entry.key_ptr.*;
    }
    unreachable;
}

fn computeDistances(
    gpa: std.mem.Allocator,
    wiring: *const WiringMap,
    start_light: u32,
) !DistanceMap {
    var distances: DistanceMap = .empty;
    var search_queue: std.ArrayList(u32) = .empty;

    try search_queue.append(gpa, start_light);
    try distances.put(gpa, start_light, 0);

    var queue_head: usize = 0;
    while (queue_head < search_queue.items.len) : (queue_head += 1) {
        const current_light = search_queue.items[queue_head];
        const current_distance = distances.get(current_light).?;

        for (wiring.get(current_light).?.items) |neighbor| {
            if (distances.contains(neighbor)) continue;
            try distances.put(gpa, neighbor, current_distance + 1);
            try search_queue.append(gpa, neighbor);
        }
    }
    return distances;
}

fn localPosition(
    light: u32,
    from_origin: *const DistanceMap,
    from_x_corner: *const DistanceMap,
    from_y_corner: *const DistanceMap,
    side: i32,
) Point {
    const origin_dist: i32 = @intCast(from_origin.get(light).?);
    const x_corner_dist: i32 = @intCast(from_x_corner.get(light).?);
    const y_corner_dist: i32 = @intCast(from_y_corner.get(light).?);
    return .{
        .x = @divExact(origin_dist - x_corner_dist + side - 1, 2),
        .y = @divExact(origin_dist - y_corner_dist + side - 1, 2),
    };
}

fn applySymmetry(symmetry: u8, point: Point) Point {
    var x = point.x;
    var y = point.y;
    if (symmetry & 1 != 0) std.mem.swap(i32, &x, &y);
    if (symmetry & 2 != 0) x = -x;
    if (symmetry & 4 != 0) y = -y;
    return .{ .x = x, .y = y };
}

fn findOrientedPosition(
    gpa: std.mem.Allocator,
    manual_text: []const u8,
    anchor_targets: [3]Point,
    query_light: u32,
) !Point {
    const anchor_lights = [3]u32{ 1, 2, 3 };
    const wiring = try parseWiringManual(gpa, manual_text);
    const side: i32 = @intCast(std.math.sqrt(wiring.count()));

    var corners: [4]u32 = undefined;
    var corner_count: usize = 0;
    var wiring_iterator = wiring.iterator();
    while (wiring_iterator.next()) |entry| {
        if (entry.value_ptr.items.len != 2) continue;
        if (corner_count == corners.len) return error.WrongCornerCount;
        corners[corner_count] = entry.key_ptr.*;
        corner_count += 1;
    }
    if (corner_count != 4) return error.WrongCornerCount;

    const from_origin = try computeDistances(gpa, &wiring, corners[0]);
    var edge_corners: [2]u32 = undefined;
    var edge_corner_count: usize = 0;
    for (corners[1..]) |corner| {
        if (from_origin.get(corner).? != side - 1) continue;
        if (edge_corner_count == 2) return error.WrongCornerCount;
        edge_corners[edge_corner_count] = corner;
        edge_corner_count += 1;
    }
    if (edge_corner_count != 2) return error.WrongCornerCount;

    const from_x_corner = try computeDistances(gpa, &wiring, edge_corners[0]);
    const from_y_corner = try computeDistances(gpa, &wiring, edge_corners[1]);

    var anchor_locals: [3]Point = undefined;
    for (anchor_lights, 0..) |light, i| {
        anchor_locals[i] = localPosition(light, &from_origin, &from_x_corner, &from_y_corner, side);
    }
    const query_local = localPosition(query_light, &from_origin, &from_x_corner, &from_y_corner, side);

    var symmetry: u8 = 0;
    while (symmetry < 8) : (symmetry += 1) {
        const first = applySymmetry(symmetry, anchor_locals[0]);
        const shift_x = anchor_targets[0].x - first.x;
        const shift_y = anchor_targets[0].y - first.y;

        var all_match = true;
        for (1..3) |i| {
            const placed = applySymmetry(symmetry, anchor_locals[i]);
            if (placed.x + shift_x != anchor_targets[i].x or
                placed.y + shift_y != anchor_targets[i].y)
            {
                all_match = false;
                break;
            }
        }
        if (!all_match) continue;

        const result = applySymmetry(symmetry, query_local);
        return .{ .x = result.x + shift_x, .y = result.y + shift_y };
    }
    return error.NoMatchingOrientation;
}

pub fn solvePart1(gpa: std.mem.Allocator, manual_text: []const u8) !u32 {
    const wiring = try parseWiringManual(gpa, manual_text);
    return findMiddleLight(gpa, &wiring);
}

pub fn solvePart2(gpa: std.mem.Allocator, manual_text: []const u8) !Point {
    const anchor_targets = [3]Point{
        .{ .x = 47, .y = 30 },
        .{ .x = 29, .y = 59 },
        .{ .x = 56, .y = 35 },
    };
    return findOrientedPosition(gpa, manual_text, anchor_targets, 2026);
}
