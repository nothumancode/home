const std = @import("std");

pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const root = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = b.standardTargetOptions(.{}),
        .optimize = optimize,
        .strip = optimize != .Debug,
    });
    b.installArtifact(b.addExecutable(.{ .name = "app", .root_module = root }));
    const tests = b.addRunArtifact(b.addTest(.{ .root_module = root }));
    b.step("test", "Run tests").dependOn(&tests.step);
}
