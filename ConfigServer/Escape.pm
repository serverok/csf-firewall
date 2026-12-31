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
package ConfigServer::Escape;

use strict;
use lib '/usr/local/csf/lib';

use Exporter qw(import);
our $VERSION     = 1.00;
our @ISA         = qw(Exporter);
our @EXPORT_OK   = qw(html uri);

my %entity = ('&' => '&amp;', '<' => '&lt;', '>' => '&gt;', '"' => '&quot;', "'" => '&#39;');

# end main
###############################################################################
# start html
#
# Make text safe to print in a web page, including inside a quoted attribute
sub html {
	my $text = shift;
	unless (defined $text) {return ""}
	$text =~ s/([&<>"'])/$entity{$1}/g;
	return $text;
}
# end html
###############################################################################
# start uri
#
# Make text safe to use as a value in a URL
sub uri {
	my $text = shift;
	unless (defined $text) {return ""}
	$text =~ s/([^A-Za-z0-9_.~:\/-])/sprintf("%%%02X",ord($1))/ge;
	return $text;
}
# end uri
###############################################################################

1;
