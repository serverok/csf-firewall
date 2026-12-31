#!/usr/bin/perl
###############################################################################
# Copyright (C) 2006-2025 Jonathan Michaelson
#
# https://github.com/waytotheweb/scripts
#
# This program is free software; you can redistribute it and/or modify it under
# the terms of the GNU General Public License as published by the Free Software
# Foundation; either version 3 of the License, or (at your option) any later
# version.
#
# This program is distributed in the hope that it will be useful, but WITHOUT
# ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
# FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
# details.
#
# You should have received a copy of the GNU General Public License along with
# this program; if not, see <https://www.gnu.org/licenses>.
###############################################################################
use strict;
use warnings;
use lib '/usr/local/csf/lib';
use Fcntl qw(:DEFAULT :flock);

# Runs once a day from /etc/cron.daily/. Stores the latest version of csf in
# /var/lib/configserver/csf.txt for the web interface

my $nosleep = (defined $ARGV[0] and $ARGV[0] eq "--nosleep");

if (my $pid = fork) {
	exit 0;
} elsif (!defined($pid)) {
	die "Error: Unable to fork: $!";
}
chdir("/");
open STDIN, "<","/dev/null";
open STDOUT, ">","/dev/null";
open STDERR, ">","/dev/null";

$0 = "csf version check";

unless (-e "/etc/csf/csf.pl") {
	unlink "/etc/cron.daily/csget";
	exit;
}

unless ($nosleep) {sleep(int(rand(60 * 60 * 6)))}

my $dir = "/var/lib/configserver";
unless (-d $dir) {mkdir ($dir,0755)}
umask(0077);

my ($version,$error);
eval {
	require ConfigServer::Config;
	require ConfigServer::URLGet;
	require ConfigServer::Update;
	my %config = ConfigServer::Config->loadconfig()->config;
	my $urlget = ConfigServer::URLGet->new($config{URLGET}, "csf", $config{URLPROXY});
	unless (defined $urlget) {$urlget = ConfigServer::URLGet->new(1, "csf", $config{URLPROXY})}
	($version,$error) = ConfigServer::Update::latest($urlget);
};
if ($@) {$error = $@}

unlink ("$dir/csf.txt","$dir/csf.txt.error","$dir/error");
my $file = defined $version ? "$dir/csf.txt" : "$dir/csf.txt.error";
$error = "Unknown error" unless (defined $error);
$error =~ s/\s+/ /g;
open (my $OUT, ">", $file) or exit 1;
flock ($OUT, LOCK_EX);
print $OUT (defined $version ? $version : $error)."\n";
close ($OUT);
