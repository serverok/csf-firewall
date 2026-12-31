###############################################################################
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
package ConfigServer::CmdLine;

use strict;

use Exporter qw(import);
our $VERSION     = 1.00;
our @ISA         = qw(Exporter);
our @EXPORT_OK   = qw(splitcmd);

# end main
###############################################################################
# start splitcmd
#
# Split a command string into a list of words, so that it can be run without a
# shell. Text in single or double quotes is kept together, as in
#   iptables -A LOGDROP -j LOG --log-prefix 'Firewall: *TCP_IN Blocked* '
# Nothing else is special: ; | > $ and ` are ordinary characters.
#
# Returns an empty list if a quote is not closed.
sub splitcmd {
	my $command = shift;
	my @words;
	my $word;

	while ($command =~ /\G(?:(\s+)|'([^']*)'|"([^"]*)"|([^\s'"]+)|(.))/gs) {
		if (defined $5) {return}
		if (defined $1) {
			if (defined $word) {push @words,$word}
			undef $word;
			next;
		}
		foreach my $part ($2,$3,$4) {
			if (defined $part) {$word .= $part}
		}
	}
	if (defined $word) {push @words,$word}

	return @words;
}
# end splitcmd
###############################################################################

1;
