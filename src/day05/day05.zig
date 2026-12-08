const std = @import("std");

const Button = union(enum) {
    append: []const u8,
    mul: u64,
    div: u64,
    replace: struct { a: []const u8, b: []const u8 },
    oct,
    bksp,
};

fn parseDec(s: []const u8) ?u64 {
    return std.fmt.parseInt(u64, s, 10) catch null;
}

fn apply(btn: Button, v: u64) ?u64 {
    var buf: [64]u8 = undefined;
    var out: [256]u8 = undefined;

    switch (btn) {
        .append => |s| {
            if (v == 0) return parseDec(s);
            const t = std.fmt.bufPrint(&buf, "{d}{s}", .{ v, s }) catch return null;
            return parseDec(t);
        },
        .mul => |m| {
            const r = @mulWithOverflow(v, m);
            if (r[1] != 0) return null;
            return r[0];
        },
        .div => |d| {
            if (d == 0) return null;
            return v / d;
        },
        .replace => |r| {
            const s = std.fmt.bufPrint(&buf, "{d}", .{v}) catch return null;
            const size = std.mem.replacementSize(u8, s, r.a, r.b);
            if (size > out.len) return null;
            _ = std.mem.replace(u8, s, r.a, r.b, &out);
            return parseDec(out[0..size]);
        },
        .oct => {
            const t = std.fmt.bufPrint(&buf, "{o}", .{v}) catch return null;
            return parseDec(t);
        },
        .bksp => return v / 10,
    }
}

fn parseButtons(init: std.process.Init, input: []const u8) !std.ArrayList(Button) {
    const gpa = init.gpa;
    var list: std.ArrayList(Button) = .empty;
    errdefer list.deinit(gpa);
    var i: usize = 0;

    while (std.mem.indexOfScalarPos(u8, input, i, '[')) |start| {
        const end = std.mem.indexOfScalarPos(u8, input, start, ']') orelse break;
        const tok = input[start + 1 .. end];
        i = end + 1;
        if (tok.len == 0) continue;
        if (std.mem.eql(u8, tok, "oct")) {
            try list.append(gpa, .oct);
        } else if (std.mem.eql(u8, tok, "bksp")) {
            try list.append(gpa, .bksp);
        } else if (tok[0] == '*') {
            try list.append(gpa, .{ .mul = try std.fmt.parseInt(u64, tok[1..], 10) });
        } else if (tok[0] == '/') {
            try list.append(gpa, .{ .div = try std.fmt.parseInt(u64, tok[1..], 10) });
        } else if (std.mem.indexOf(u8, tok, "->")) |p| {
            try list.append(gpa, .{ .replace = .{ .a = tok[0..p], .b = tok[p + 2 ..] } });
        } else {
            try list.append(gpa, .{ .append = tok });
        }
    }
    return list;
}

fn sumReachable(init: std.process.Init, buttons: []const Button, max_presses: usize) !u64 {
    const gpa = init.gpa;
    var seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
    defer seen.deinit(gpa);
    var frontier: std.ArrayList(u64) = .empty;
    defer frontier.deinit(gpa);
    var next: std.ArrayList(u64) = .empty;
    defer next.deinit(gpa);

    try seen.put(gpa, 0, {});
    try frontier.append(gpa, 0);

    var step: usize = 0;
    while (step < max_presses) : (step += 1) {
        next.clearRetainingCapacity();
        for (frontier.items) |v| {
            for (buttons) |b| {
                const r = apply(b, v) orelse continue;
                const gop = try seen.getOrPut(gpa, r);
                if (!gop.found_existing) try next.append(gpa, r);
            }
        }
        std.mem.swap(std.ArrayList(u64), &frontier, &next);
    }

    var sum: u64 = 0;
    var it = seen.keyIterator();
    while (it.next()) |k| sum += k.*;
    return sum;
}

fn sumReachableAll(init: std.process.Init, buttons: []const Button, max_value: u64) !u64 {
    const gpa = init.gpa;

    const seen = try gpa.alloc(bool, max_value + 1);
    defer gpa.free(seen);
    @memset(seen, false);

    var queue: std.ArrayList(u64) = .empty;
    defer queue.deinit(gpa);

    seen[0] = true;
    try queue.append(gpa, 0);

    var head: usize = 0;
    while (head < queue.items.len) : (head += 1) {
        const v = queue.items[head];
        for (buttons) |b| {
            const r = apply(b, v) orelse continue;
            if (r > max_value) continue;
            if (seen[@intCast(r)]) continue;
            seen[@intCast(r)] = true;
            try queue.append(gpa, r);
        }
    }
    var sum: u64 = 0;
    for (seen, 0..) |s, i| {
        if (s) sum += i;
    }
    return sum;
}

pub fn solvePart1(init: std.process.Init, input: []const u8) !u64 {
    const gpa = init.gpa;
    var buttons = try parseButtons(init, input);
    defer buttons.deinit(gpa);

    //std.debug.print("parsed {d} buttons\n", .{buttons.items.len});
    //for (buttons.items) |b| std.debug.print("  {any}\n", .{b});

    return sumReachable(init, buttons.items, 3);
}

pub fn solvePart2(init: std.process.Init, input: []const u8) !u64 {
    const gpa = init.gpa;
    var buttons = try parseButtons(init, input);
    defer buttons.deinit(gpa);
    return sumReachableAll(init, buttons.items, 9999);
}
