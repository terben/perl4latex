# Macht ein frisch gebautes Perl verschiebbar: Ersetzt die beim Build fest
# eingetragenen Ordner in Config.pm und Config_heavy.pl durch den Ordner, in dem
# Perl zur Laufzeit liegt. Vorbild: das Vorgehen von TeX Live fuer TLPerl.
#
# Aufruf: perl relocate-config.pl <Paketordner> <Build-Installationsordner> <Compilerordner>
#
# Bricht ab, wenn Perl den Aufbau dieser Dateien geaendert hat.
use strict;
use warnings;

my ($package, $inst, $compiler) = @ARGV;
die "Aufruf: relocate-config.pl PAKET INST COMPILER\n" unless defined $compiler;
s{/}{\\}g, s{\\+$}{} for $inst, $compiler;

# Neutraler Ersatz fuer den Compilerordner. Er wird zur Laufzeit nicht benoetigt.
my $neutral = 'C:\\mingw64';
my $mark = '@PERL4LATEX_ROOT@';

my $rootdir_code = <<'CODE';
# Changed by the Perl4LaTeX project (since December 2026): the fixed build folders in
# this file were replaced by $rootdir, the folder Perl is actually located in.
my $rootdir = __FILE__;
$rootdir =~ s![\\/][^\\/]*[\\/][^\\/]*$!!;
$rootdir =~ s!/!\\!g;

CODE

sub slurp { my $f = shift; open my $h, '<:raw', $f or die "$f: $!\n"; local $/; my $t = <$h>; $t =~ s/\r\n/\n/g; return $t }
sub spew  { my ($f, $t) = @_; chmod 0644, $f; open my $h, '>:raw', $f or die "$f: $!\n"; print $h $t; close $h or die "$f: $!\n" }
sub once  { my ($what, $n) = @_; die "Unerwarteter Aufbau: $what ($n Treffer statt 1)\n" unless $n == 1 }

# --- Config.pm: Werte stehen als '...' mit doppelten Backslashes -------------
{
    my $file = "$package/lib/Config.pm";
    my $t = slurp($file);
    (my $i = $inst) =~ s/\\/\\\\/g;
    (my $c = $compiler) =~ s/\\/\\\\/g;
    (my $n = $neutral) =~ s/\\/\\\\/g;
    $t =~ s/\Q$c\E/$n/gi;
    my $count = ($t =~ s/'\Q$i\E([^'\$\@"]*)'/"\$rootdir$1"/gi);
    die "Config.pm: keine Pfade gefunden\n" unless $count;
    once('Config.pm, tie', scalar($t =~ s/^(?=# tie returns the object)/$rootdir_code/mg));
    spew($file, $t);
}

# --- Config_heavy.pl: Werte stehen in nicht interpolierenden Here-Dokumenten --
{
    my $file = "$package/lib/Config_heavy.pl";
    my $t = slurp($file);
    $t =~ s/\Q$compiler\E/$neutral/gi;
    die "Config_heavy.pl: keine Pfade gefunden\n" unless $t =~ s/\Q$inst\E/$mark/gi;
    once('Config_heavy.pl, Anfang', scalar($t =~ s/^(?=local \*_ = \\my \$a;)/$rootdir_code/mg));
    once('Config_heavy.pl, !END!', scalar($t =~ s/^(\$_ = <<'!END!';\n.*?\n!END!\n)/$1s!\\\@PERL4LATEX_ROOT\\\@!\$rootdir!g;\n/msg));
    once('Config_heavy.pl, EOVIRTUAL', scalar($t =~ s/^(EOVIRTUAL\n)/$1\$Config_SH_expanded =~ s!\\\@PERL4LATEX_ROOT\\\@!\$rootdir!g;\n/mg));
    spew($file, $t);
}
print "OK\n";
