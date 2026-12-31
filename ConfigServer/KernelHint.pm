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
package ConfigServer::KernelHint;

use strict;
use lib '/usr/local/csf/lib';
use POSIX qw(uname);

use Exporter qw(import);
our $VERSION     = 1.00;
our @ISA         = qw(Exporter);
our @EXPORT_OK   = qw(kernelhint);

# end main
###############################################################################
# start kernelhint
#
# Some distributions ship the iptables modules in a package that is not
# installed by default, for example RHEL 10. If modules that csf needs are
# missing for the running kernel, return advice on what to install
sub kernelhint {
	my $modprobe = shift;
	my $release = (uname())[2];
	unless ($release =~ /\A[\w.+~-]+\z/ and -d "/lib/modules/$release") {return ""}
	unless ($modprobe ne "" and -x $modprobe) {return ""}

	my @missing;
	foreach my $module ("xt_multiport","xt_limit","xt_conntrack","xt_LOG","xt_owner","xt_connlimit","xt_recent") {
		if (system($modprobe,"-n","-q",$module) != 0) {push @missing, $module}
	}
	unless (@missing) {return ""}

	my $package = "kernel-modules-extra-$release";
	if (-e "/etc/debian_version") {$package = "linux-modules-extra-$release"}
	return "The running kernel [$release] has no module for: ".join(", ",@missing).". These may be in the package $package. If you updated the kernel, a reboot may be needed first";
}
# end kernelhint
###############################################################################

1;
