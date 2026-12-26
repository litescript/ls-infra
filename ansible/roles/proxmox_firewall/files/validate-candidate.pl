#!/usr/bin/perl

use strict;
use warnings;
use PVE::Firewall;

local $SIG{__WARN__} = sub { die @_ };

my $directory = shift @ARGV
    or die "Missing candidate configuration directory\n";

for my $file ('cluster.fw', 'host.fw') {
    die "Missing candidate file: $file\n"
        unless -f "$directory/$file";
}

my $cluster = PVE::Firewall::load_clusterfw_conf(
    "$directory/cluster.fw"
);

my $host = PVE::Firewall::load_hostfw_conf(
    $cluster,
    "$directory/host.fw"
);

die "Candidate input policy must be DROP\n"
    unless ($cluster->{options}->{policy_in} // '') eq 'DROP';

die "Candidate output policy must be ACCEPT\n"
    unless ($cluster->{options}->{policy_out} // '') eq 'ACCEPT';

# Compile the enabled configuration without activating it.
$cluster->{options}->{enable} = 1;

my ($ipv4, $ipsets, $ipv6, $ebtables) =
    PVE::Firewall::compile($cluster, $host, undef, undef);

for my $entry (['IPv4', $ipv4], ['IPv6', $ipv6]) {
    my ($family, $ruleset) = @$entry;

    for my $direction ('IN', 'OUT') {
        my $chain = "PVEFW-HOST-$direction";
        my $rules = $ruleset->{filter}->{$chain};

        die "Missing or empty $family chain: $chain\n"
            unless ref($rules) eq 'ARRAY' && @$rules;

        print "=== $family $chain ===\n";
        print "$_\n" for @$rules;
        print "\n";
    }
}

print "PASS: Candidate firewall compiled successfully\n";
