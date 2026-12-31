# Listet DLLs auf, die Programme und Module im angegebenen Ordner benoetigen und
# die weder zu Windows 10/11 noch zu diesem Perl gehoeren.
# Aufruf: perl check-imports.pl <Perl-Ordner>     Ausgabe: "ALL-OK <Anzahl>" oder "FOREIGN ..."
use strict;
use warnings;
use File::Find;

# Bestandteile jeder Windows-10/11-Installation. Neue Eintraege nur ergaenzen,
# wenn die DLL sicher zu Windows gehoert (nicht: vcruntime*, msvcp*, libgcc*, ...).
my %windows = map { $_ => 1 } qw(
    advapi32.dll comctl32.dll comdlg32.dll gdi32.dll kernel32.dll mpr.dll
    netapi32.dll ntdll.dll odbc32.dll odbccp32.dll ole32.dll oleaut32.dll
    shell32.dll ucrtbase.dll user32.dll userenv.dll version.dll winhttp.dll
    winmm.dll winspool.drv ws2_32.dll
);

sub imports {
    my $file = shift;
    open my $h, '<:raw', $file or die "$file: $!\n";
    my $d = do { local $/; <$h> };
    my $pe = unpack 'V', substr($d, 0x3c, 4);
    die "$file: keine PE-Datei\n" unless substr($d, $pe, 4) eq "PE\0\0";
    my ($sections, $optsize) = unpack 'x2 v x12 v', substr($d, $pe + 4, 20);
    my $opt = $pe + 24;
    die "$file: kein 64-Bit-Programm\n" unless unpack('v', substr($d, $opt, 2)) == 0x20b;
    my @sec = map { [unpack 'x8 V4', substr($d, $opt + $optsize + 40 * $_, 40)] } 0 .. $sections - 1;
    my $offset = sub {
        my $rva = shift;
        for (@sec) {
            my ($vsize, $va, $rawsize, $raw) = @$_;
            return $raw + $rva - $va if $rva >= $va && $rva < $va + ($vsize > $rawsize ? $vsize : $rawsize);
        }
        die "$file: ungueltige Adresse\n";
    };
    my @dll;
    # Verzeichnis 1: Importe (20 Byte je Eintrag, Name an Offset 12),
    # Verzeichnis 13: verzoegerte Importe (32 Byte je Eintrag, Name an Offset 4).
    for ([1, 20, 12], [13, 32, 4]) {
        my ($dir, $size, $name_at) = @$_;
        my $rva = unpack 'V', substr($d, $opt + 112 + 8 * $dir, 4) or next;
        for (my $p = $offset->($rva); ; $p += $size) {
            my $name = unpack 'V', substr($d, $p + $name_at, 4) or last;
            push @dll, lc unpack 'Z*', substr($d, $offset->($name), 260);
        }
    }
    return @dll;
}

# Das Skript laeuft mit dem zu pruefenden Perl. Nur dessen eigene DLL ist zulaessig,
# nicht die einer anderen Perl-Version.
my $own_dll = sprintf 'perl%vd', $^V;
$own_dll =~ s/^perl(\d+)\.(\d+)\..*/perl$1$2.dll/;

my $root = shift or die "Aufruf: check-imports.pl ORDNER\n";
my $count = 0;
my %foreign;
find({ no_chdir => 1, wanted => sub {
    return unless -f && /\.(?:exe|dll)$/i;
    my $file = $_;
    $count++;
    for my $dll (imports($file)) {
        next if $windows{$dll} || $dll =~ /^api-ms-win-/ || $dll eq $own_dll;
        $foreign{$dll} = $file;
    }
} }, $root);
print %foreign ? 'FOREIGN ' . join(', ', map { "$_ (in $foreign{$_})" } sort keys %foreign) . "\n" : "ALL-OK $count\n";
