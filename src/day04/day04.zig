const std = @import("std");

fn parseRows(gpa: std.mem.Allocator, data: []const u8) !std.ArrayList([]const u8) {
    var rows: std.ArrayList([]const u8) = .empty;
    errdefer rows.deinit(gpa);

    var line_iter = std.mem.tokenizeAny(u8, data, "\r\n");
    while (line_iter.next()) |line| {
        const barcode = std.mem.trim(u8, line, "\t");
        if (barcode.len == 0) continue;
        try rows.append(gpa, line);
    }
    return rows;
}

fn isValidPeriod(barcode: []const u8, period_length: usize) bool {
    for (0..period_length) |residue| {
        var class_color: u8 = '?';
        var position = residue;
        while (position < barcode.len) : (position += period_length) {
            const color = barcode[position];
            if (color == '?') continue;
            if (class_color == '?') {
                class_color = color;
            } else if (class_color != color) return false;
        }
    }
    return true;
}

fn minimumInstructions(barcode: []const u8) u64 {
    var period_length: usize = 1;
    while (period_length < barcode.len) : (period_length += 1) {
        if (isValidPeriod(barcode, period_length)) return period_length;
    }
    return barcode.len;
}

fn joinRows(gpa: std.mem.Allocator, data: []const u8) !std.ArrayList(u8) {
    var joined: std.ArrayList(u8) = .empty;
    errdefer joined.deinit(gpa);
    var line_iter = std.mem.tokenizeAny(u8, data, "\r\n");
    while (line_iter.next()) |line| {
        try joined.appendSlice(gpa, std.mem.trim(u8, line, " \t"));
    }
    return joined;
}

pub fn solvePart1(init: std.process.Init, data: []const u8) !u64 {
    const gpa = init.gpa;

    var barcodes = try parseRows(gpa, data);
    defer barcodes.deinit(gpa);

    var total_instructions: u64 = 0;
    for (barcodes.items) |barcode| {
        total_instructions += minimumInstructions(barcode);
    }
    return total_instructions;
}

pub fn solvePart2(init: std.process.Init, data: []const u8) !u64 {
    const gpa = init.gpa;
    var giant_barcode = try joinRows(gpa, data);
    defer giant_barcode.deinit(gpa);

    return minimumInstructions(giant_barcode.items);
}
