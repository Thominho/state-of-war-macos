#!/usr/bin/perl
# notofu.pl <src.ttf> <dst.ttf>
#
# Writes a copy of a TrueType font whose .notdef glyph (glyph 0) is empty and
# zero-width, and whose head.fontRevision is raised to 99.0 so Wine prefers it
# over a same-named font with a lower version.
#
# Why: State of War passes the terminating NUL of every string to
# ExtTextOutW. Windows shows nothing for it; Wine with the macOS copies of
# Times New Roman / Tahoma / Arial draws the .notdef glyph, a little box.
#
# Only run it on fonts you are licensed to use; the copies stay inside your
# own Wine prefix.
use strict;
use warnings;

my ($src, $dst) = @ARGV;
die "usage: $0 <src.ttf> <dst.ttf>\n" unless defined $dst;

open(my $in, '<:raw', $src) or die "cannot read $src: $!\n";
local $/;
my $d = <$in>;
close $in;

my $sig = substr($d, 0, 4);
die "not a plain TrueType font: $src\n"
  unless $sig eq "\x00\x01\x00\x00" or $sig eq 'true';

my $num = unpack('n', substr($d, 4, 2));
my %t;
for my $i (0 .. $num - 1) {
  my ($tag, undef, $off, $len) = unpack('a4 N N N', substr($d, 12 + 16 * $i, 16));
  $t{$tag} = [$off, $len];
}
for my $need (qw(head loca glyf hmtx)) {
  die "missing '$need' table in $src\n" unless $t{$need};
}

my $head = $t{head}[0];
my $loca_fmt = unpack('n!', substr($d, $head + 50, 2));    # 0 = short, 1 = long
my $loca = $t{loca}[0];
my ($g0, $g1);
if ($loca_fmt == 0) {
  ($g0, $g1) = map { $_ * 2 } unpack('n n', substr($d, $loca, 4));
} else {
  ($g0, $g1) = unpack('N N', substr($d, $loca, 8));
}

# glyph 0: numberOfContours=0, bbox=0, instructionLength=0 -> valid empty glyph
if ($g1 - $g0 >= 12) {
  substr($d, $t{glyf}[0] + $g0, 12) = pack('n6', 0, 0, 0, 0, 0, 0);
}
# glyph 0 advance width = 0 (first hmtx entry)
substr($d, $t{hmtx}[0], 2) = pack('n', 0);
# head.fontRevision = 99.0 (16.16 fixed)
substr($d, $head + 4, 4) = pack('N', 99 << 16);

open(my $out, '>:raw', $dst) or die "cannot write $dst: $!\n";
print $out $d;
close $out;
print "wrote $dst\n";
