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
## no critic (RequireUseWarnings, ProhibitExplicitReturnUndef, ProhibitMixedBooleanOperators, RequireBriefOpen)
# start main
package ConfigServer::CheckIP;

use strict;
use lib '/usr/local/csf/lib';
use Carp;
use Net::IP;
use ConfigServer::Config;

use Exporter qw(import);
our $VERSION     = 1.04;
our @ISA         = qw(Exporter);
our @EXPORT_OK   = qw(checkip cccheckip);

my $ipv4reg = ConfigServer::Config->ipv4reg;
my $ipv6reg = ConfigServer::Config->ipv6reg;

# end main
###############################################################################
# start checkip
#
# checkip(\$ip) or checkip(\$ip, {allow_zero_mask => 1})
#
# Returns 4 or 6 for a valid IPv4/IPv6 address or CIDR, otherwise 0.
#
# A "/0" mask matches every address on the internet, so it is refused unless
# the caller sets allow_zero_mask. Only set it for data the server admin typed
# in, i.e. local files in /etc/csf/ and the csf command line, never for data
# that was downloaded or read from a log file.
sub checkip {
	my $ipin = shift;
	my $opts = shift;
	my $ret = 0;
	my $ipref = 0;
	my $ip;
	my $cidr;
	my $value = $ipin;
	my $mincidr = 1;
	if (ref $opts and $opts->{allow_zero_mask}) {$mincidr = 0}
	if (ref $ipin) {
		$value = ${$ipin};
		$ipref = 1;
	}
	unless (defined $value and $value ne "") {return 0}

	# Keep empty and extra fields so that "1.2.3.4/" and "1.2.3.4/24/junk" are
	# refused instead of having the unchecked part silently ignored here while
	# it is still present in the string that the caller goes on to use
	my @parts = split(/\//,$value,-1);
	if (@parts > 2) {return 0}
	($ip,$cidr) = @parts;
	if (@parts == 2 and $cidr !~ /\A[0-9]{1,3}\z/) {return 0}
	my $testip = $ip;

	if ($ip =~ /\A$ipv4reg\z/) {
		$ret = 4;
		if (defined $cidr) {
			unless ($cidr >= $mincidr && $cidr <= 32) {return 0}
		}
		if ($ip eq "127.0.0.1") {return 0}
	}

	if ($ip =~ /\A$ipv6reg\z/) {
		$ret = 6;
		if (defined $cidr) {
			unless ($cidr >= $mincidr && $cidr <= 128) {return 0}
		}
		$ip =~ s/://g;
		$ip =~ s/^0*//g;
		if ($ip eq "1") {return 0}
		if ($ipref) {
			eval {
				local $SIG{__DIE__} = undef;
				my $netip = Net::IP->new($testip);
				my $myip = $netip->short();
				if ($myip ne "") {
					if (!defined $cidr) {
						${$ipin} = $myip;
					} else {
						${$ipin} = $myip."/".$cidr;
					}
				}
			};
			if ($@) {return 0}
		}
	}

	return $ret;
}
# end checkip
###############################################################################
# start cccheckip
sub cccheckip {
	my $ipin = shift;
	my $opts = shift;
	my $ret = 0;
	my $ipref = 0;
	my $ip;
	my $cidr;
	my $value = $ipin;
	my $mincidr = 1;
	if (ref $opts and $opts->{allow_zero_mask}) {$mincidr = 0}
	if (ref $ipin) {
		$value = ${$ipin};
		$ipref = 1;
	}
	unless (defined $value and $value ne "") {return 0}

	# Keep empty and extra fields so that "1.2.3.4/" and "1.2.3.4/24/junk" are
	# refused instead of having the unchecked part silently ignored here while
	# it is still present in the string that the caller goes on to use
	my @parts = split(/\//,$value,-1);
	if (@parts > 2) {return 0}
	($ip,$cidr) = @parts;
	if (@parts == 2 and $cidr !~ /\A[0-9]{1,3}\z/) {return 0}
	my $testip = $ip;

	if ($ip =~ /\A$ipv4reg\z/) {
		$ret = 4;
		if (defined $cidr) {
			unless ($cidr >= $mincidr && $cidr <= 32) {return 0}
		}
		if ($ip eq "127.0.0.1") {return 0}
		my $type;
		eval {
			local $SIG{__DIE__} = undef;
			my $netip = Net::IP->new($testip);
			$type = $netip->iptype();
		};
		if ($@) {return 0}
		if ($type ne "PUBLIC") {return 0}
	}

	if ($ip =~ /\A$ipv6reg\z/) {
		$ret = 6;
		if (defined $cidr) {
			unless ($cidr >= $mincidr && $cidr <= 128) {return 0}
		}
		$ip =~ s/://g;
		$ip =~ s/^0*//g;
		if ($ip eq "1") {return 0}
		if ($ipref) {
			eval {
				local $SIG{__DIE__} = undef;
				my $netip = Net::IP->new($testip);
				my $myip = $netip->short();
				if ($myip ne "") {
					if (!defined $cidr) {
						${$ipin} = $myip;
					} else {
						${$ipin} = $myip."/".$cidr;
					}
				}
			};
			if ($@) {return 0}
		}
	}

	return $ret;
}
# end cccheckip
###############################################################################

1;
