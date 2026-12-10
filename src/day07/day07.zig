const std = @import("std");

pub const Point = struct { x: i64, y: i64 };

const Instruction = union(enum) {
    fixed: Point,
    offset: struct { origin_name: []const u8, delta: Point },
    midpoint: struct { first_name: []const u8, second_name: []const u8 },
};

const Constraint = struct { name: []const u8, instruction: Instruction };
const ResolvedLocations = std.StringHashMapUnmanaged(Point);

fn parsePoint(point_text: []const u8) !Point {
    const comma_index = std.mem.indexOfScalar(u8, point_text, ',') orelse return error.MissingComma;
    return .{
        .x = try std.fmt.parseInt(i64, point_text[0..comma_index], 10),
        .y = try std.fmt.parseInt(i64, point_text[comma_index + 1 ..], 10),
    };
}

fn parseConstraints(gpa: std.mem.Allocator, manual_text: []const u8) !std.ArrayList(Constraint) {
    var constraints: std.ArrayList(Constraint) = .empty;

    var manual_lines = std.mem.tokenizeAny(u8, manual_text, "\r\n");
    while (manual_lines.next()) |manual_line| {
        var words = std.mem.tokenizeScalar(u8, manual_line, ' ');

        const location_name = words.next() orelse return error.MalformedLine;
        _ = words.next() orelse return error.MalformedLine; // the word "is"
        const kind_word = words.next() orelse return error.MalformedLine;

        const instruction: Instruction = if (std.mem.eql(u8, kind_word, "at")) .{
            .fixed = try parsePoint(words.next() orelse return error.MalformedLine),
        } else if (std.mem.eql(u8, kind_word, "between")) blk: {
            const first_name = words.next() orelse return error.MalformedLine;
            _ = words.next() orelse return error.MalformedLine; // the word "and"
            const second_name = words.next() orelse return error.MalformedLine;
            break :blk .{ .midpoint = .{ .first_name = first_name, .second_name = second_name } };
        } else blk: {
            _ = words.next() orelse return error.MalformedLine; // the word "from"
            const origin_name = words.next() orelse return error.MalformedLine;
            break :blk .{ .offset = .{
                .origin_name = origin_name,
                .delta = try parsePoint(kind_word),
            } };
        };

        try constraints.append(gpa, .{ .name = location_name, .instruction = instruction });
    }

    return constraints;
}

fn locateByName(gpa: std.mem.Allocator, manual_text: []const u8, wanted_name: []const u8) !Point {
    const constraints = try parseConstraints(gpa, manual_text);
    var known: ResolvedLocations = .empty;

    std.debug.print("constraints: {d}\n", .{constraints.items.len});

    var learned_something = true;
    var pass_number: usize = 0;

    while (learned_something) {
        learned_something = false;
        pass_number += 1;
        for (constraints.items) |constraint| {
            switch (constraint.instruction) {
                .fixed => |fixed_point| {
                    if (try learn(gpa, &known, constraint.name, fixed_point)) learned_something = true;
                },
                .offset => |offset| {
                    const target = known.get(constraint.name);
                    const origin = known.get(offset.origin_name);
                    if (origin) |origin_point| {
                        const found: Point = .{
                            .x = origin_point.x + offset.delta.x,
                            .y = origin_point.y + offset.delta.y,
                        };
                        if (try learn(gpa, &known, constraint.name, found)) learned_something = true;
                    } else if (target) |target_point| {
                        const found: Point = .{
                            .x = target_point.x - offset.delta.x,
                            .y = target_point.y - offset.delta.y,
                        };
                        if (try learn(gpa, &known, offset.origin_name, found)) learned_something = true;
                    }
                },
                .midpoint => |midpoint| {
                    const middle = known.get(constraint.name);
                    const first = known.get(midpoint.first_name);
                    const second = known.get(midpoint.second_name);

                    if (first != null and second != null) {
                        const x_sum = first.?.x + second.?.x;
                        const y_sum = first.?.y + second.?.y;
                        if (@rem(x_sum, 2) != 0 or @rem(y_sum, 2) != 0) return error.NonIntegerMidpoint;
                        const found: Point = .{ .x = @divExact(x_sum, 2), .y = @divExact(y_sum, 2) };
                        if (try learn(gpa, &known, constraint.name, found)) learned_something = true;
                    } else if (middle != null and first != null) {
                        const found: Point = .{
                            .x = 2 * middle.?.x - first.?.x,
                            .y = 2 * middle.?.y - first.?.y,
                        };
                        if (try learn(gpa, &known, midpoint.second_name, found)) learned_something = true;
                    } else if (middle != null and second != null) {
                        const found: Point = .{
                            .x = 2 * middle.?.x - second.?.x,
                            .y = 2 * middle.?.y - second.?.y,
                        };
                        if (try learn(gpa, &known, midpoint.first_name, found)) learned_something = true;
                    }
                },
            }
        }
        std.debug.print("pass {d}: known {d}, learned_something {}\n", .{ pass_number, known.count(), learned_something });
        if (known.get(wanted_name)) |wanted_point| return wanted_point;
    }

    return error.UnknownLocation;
}

fn locateBySolvingEquations(
    gpa: std.mem.Allocator,
    manual_text: []const u8,
    wanted_name: []const u8,
) !Point {
    const constraints = try parseConstraints(gpa, manual_text);
    var column_of_name: std.StringHashMapUnmanaged(usize) = .empty;
    for (constraints.items) |constraint| {
        _ = try column_of_name.getOrPutValue(gpa, constraint.name, column_of_name.count());
        switch (constraint.instruction) {
            .fixed => {},
            .offset => |offset| {
                _ = try column_of_name.getOrPutValue(gpa, offset.origin_name, column_of_name.count());
            },
            .midpoint => |midpoint| {
                _ = try column_of_name.getOrPutValue(gpa, midpoint.first_name, column_of_name.count());
                _ = try column_of_name.getOrPutValue(gpa, midpoint.second_name, column_of_name.count());
            },
        }
    }

    const variable_count = column_of_name.count();
    const row_count = constraints.items.len;
    const x_answer_column = variable_count;
    const y_answer_column = variable_count + 1;
    const column_count = variable_count + 2;

    const matrix = try gpa.alloc(f64, row_count * column_count);
    @memset(matrix, 0);

    for (constraints.items, 0..) |constraint, row| {
        const row_start = row * column_count;
        const name_column = column_of_name.get(constraint.name).?;

        switch (constraint.instruction) {
            .fixed => |fixed_point| {
                matrix[row_start + name_column] = 1;
                matrix[row_start + x_answer_column] = @floatFromInt(fixed_point.x);
                matrix[row_start + y_answer_column] = @floatFromInt(fixed_point.y);
            },
            .offset => |offset| {
                const origin_column = column_of_name.get(offset.origin_name).?;
                matrix[row_start + name_column] += 1;
                matrix[row_start + origin_column] -= 1;
                matrix[row_start + x_answer_column] = @floatFromInt(offset.delta.x);
                matrix[row_start + y_answer_column] = @floatFromInt(offset.delta.y);
            },
            .midpoint => |midpoint| {
                const first_column = column_of_name.get(midpoint.first_name).?;
                const second_column = column_of_name.get(midpoint.second_name).?;
                matrix[row_start + name_column] += 2;
                matrix[row_start + first_column] -= 1;
                matrix[row_start + second_column] -= 1;
            },
        }
    }

    const no_pivot = std.math.maxInt(usize);
    const pivot_column_of_row = try gpa.alloc(usize, row_count);
    @memset(pivot_column_of_row, no_pivot);

    var next_pivot_row: usize = 0;
    for (0..variable_count) |column| {
        if (next_pivot_row >= row_count) break;

        var best_row = next_pivot_row;
        var best_size: f64 = 0;
        for (next_pivot_row..row_count) |row| {
            const size = @abs(matrix[row * column_count + column]);
            if (size > best_size) {
                best_size = size;
                best_row = row;
            }
        }
        if (best_size < 1e-9) continue;

        for (0..column_count) |swap_column| {
            std.mem.swap(
                f64,
                &matrix[next_pivot_row * column_count + swap_column],
                &matrix[best_row * column_count + swap_column],
            );
        }
        const pivot_start = next_pivot_row * column_count;
        const pivot_value = matrix[pivot_start + column];
        for (0..column_count) |scale_column| matrix[pivot_start + scale_column] /= pivot_value;

        for (0..row_count) |row| {
            if (row == next_pivot_row) continue;
            const row_start = row * column_count;
            const factor = matrix[row_start + column];
            if (factor == 0) continue;
            for (0..column_count) |subtract_column| {
                matrix[row_start + subtract_column] -= factor * matrix[pivot_start + subtract_column];
            }
        }

        pivot_column_of_row[next_pivot_row] = column;
        next_pivot_row += 1;
    }

    const wanted_column = column_of_name.get(wanted_name) orelse return error.UnknownLocation;
    for (0..next_pivot_row) |row| {
        if (pivot_column_of_row[row] != wanted_column) continue;

        const row_start = row * column_count;
        for (0..variable_count) |column| {
            if (column == wanted_column) continue;
            if (@abs(matrix[row_start + column]) > 1e-9) return error.LocationNotDetermined;
        }
        return .{
            .x = @intFromFloat(@round(matrix[row_start + x_answer_column])),
            .y = @intFromFloat(@round(matrix[row_start + y_answer_column])),
        };
    }
    return error.LocationNotDetermined;
}

fn learn(gpa: std.mem.Allocator, known: *ResolvedLocations, name: []const u8, point: Point) !bool {
    if (known.contains(name)) return false;
    try known.put(gpa, name, point);
    return true;
}

pub fn solvePart1(gpa: std.mem.Allocator, manual_text: []const u8) !Point {
    return locateByName(gpa, manual_text, "SHOVEL");
}

pub fn solvePart2(gpa: std.mem.Allocator, manual_text: []const u8) !Point {
    return locateBySolvingEquations(gpa, manual_text, "X");
}
