const std = @import("std");

const Entry = struct { id: u64, count: u32 };

pub fn solvePart1(gpa: std.mem.Allocator, input: []const u8) !u64 {
    var counts: std.AutoHashMapUnmanaged(u64, u32) = .empty;
    defer counts.deinit(gpa);

    var lines = std.mem.tokenizeAny(u8, input, "\r\n");
    while (lines.next()) |line| {
        const id = try std.fmt.parseInt(u64, line, 10);
        const gop = try counts.getOrPut(gpa, id);
        if (!gop.found_existing) {
            gop.value_ptr.* = 0;
        }
        gop.value_ptr.* += 1;
    }

    var top = [3]Entry{
        .{ .id = 0, .count = 0 },
        .{ .id = 0, .count = 0 },
        .{ .id = 0, .count = 0 },
    };

    var it = counts.iterator();
    while (it.next()) |kv| {
        const e = Entry{ .id = kv.key_ptr.*, .count = kv.value_ptr.* };
        if (e.count > top[0].count) {
            top[2] = top[1];
            top[1] = top[0];
            top[0] = e;
        } else if (e.count > top[1].count) {
            top[2] = top[1];
            top[1] = e;
        } else if (e.count > top[2].count) {
            top[2] = e;
        }
    }
    return top[0].id * top[1].id * top[2].id;
}

pub fn solvePart2(gpa: std.mem.Allocator, input: []const u8) !u64 {
    var counts: std.AutoHashMapUnmanaged(u64, u32) = .empty;
    defer counts.deinit(gpa);

    var lines = std.mem.tokenizeAny(u8, input, "\r\n");
    while (lines.next()) |line| {
        const id = try std.fmt.parseInt(u64, line, 10);
        const gop = try counts.getOrPut(gpa, id);
        if (!gop.found_existing) {
            gop.value_ptr.* = 0;
        }
        gop.value_ptr.* += 1;
    }

    const max = std.math.maxInt(u32);
    var bottom = [3]Entry{
        .{ .id = 1, .count = max },
        .{ .id = 1, .count = max },
        .{ .id = 1, .count = max },
    };

    var it = counts.iterator();
    while (it.next()) |kv| {
        const e = Entry{ .id = kv.key_ptr.*, .count = kv.value_ptr.* };
        if (e.count < bottom[0].count) {
            bottom[2] = bottom[1];
            bottom[1] = bottom[0];
            bottom[0] = e;
        } else if (e.count < bottom[1].count) {
            bottom[2] = bottom[1];
            bottom[1] = e;
        } else if (e.count < bottom[2].count) {
            bottom[2] = e;
        }
    }

    std.debug.print("Bottom 3: {d}, {d}, {d}\n", .{ bottom[0].id, bottom[1].id, bottom[2].id });
    return bottom[0].id * bottom[1].id * bottom[2].id;
}

fn lessByCount(_: void, a: Entry, b: Entry) bool {
    return a.count < b.count;
}
