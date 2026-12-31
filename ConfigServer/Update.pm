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
package ConfigServer::Update;

use strict;
use lib '/usr/local/csf/lib';
use Fcntl qw(:DEFAULT :flock);
use File::Temp;
use IPC::Open3;
use ConfigServer::Slurp qw(slurp);

use Exporter qw(import);
our $VERSION     = 1.00;
our @ISA         = qw(Exporter);
our @EXPORT_OK   = qw();

my $serverlist = "/etc/csf/downloadservers";
my $defaultserver = "github.com/serverok/csf-firewall";
my $sourcedir = "/usr/src";

# end main
###############################################################################
# start servers
#
# The servers to download csf from, in order of preference. A line in
# /etc/csf/downloadservers is one of:
#
#   github.com/OWNER/REPOSITORY   version.txt in the branch "main" has the
#                                 latest version, and there is a tag with the
#                                 name v[version]
#   HOST                          has /csf/version.txt, /csf/changelog.txt and
#                                 /csf.tgz
sub servers {
	my @servers;
	if (-e $serverlist) {
		foreach my $line (slurp($serverlist)) {
			$line =~ s/#.*$//;
			$line =~ s/^\s+|\s+$//g;
			$line =~ s/^https:\/\///;
			$line =~ s/\/+$//;
			if ($line =~ /\A[A-Za-z0-9][A-Za-z0-9.-]*(?::\d+)?(?:\/[A-Za-z0-9_.-]+)*\z/) {push @servers, $line}
		}
	}
	unless (@servers) {@servers = ($defaultserver)}
	return @servers;
}
# end servers
###############################################################################
# start url
#
# The address of "version", "changelog" or "package" on a server. This is always
# https, as the files are installed as root
sub url {
	my ($server,$type,$version) = @_;
	if ($server =~ /\Agithub\.com\/([^\/]+\/[^\/]+)\z/) {
		my $repository = $1;
		if ($type eq "version") {return "https://raw.githubusercontent.com/$repository/main/version.txt"}
		if ($type eq "changelog") {return "https://raw.githubusercontent.com/$repository/main/changelog.txt"}
		return "https://github.com/$repository/archive/refs/tags/v$version.tar.gz";
	}
	if ($type eq "version") {return "https://$server/csf/version.txt"}
	if ($type eq "changelog") {return "https://$server/csf/changelog.txt"}
	return "https://$server/csf.tgz";
}
# end url
###############################################################################
# start changelog
sub changelog {
	my @servers = &servers;
	return &url($servers[0],"changelog");
}
# end changelog
###############################################################################
# start newer
#
# True if the first version is newer than the second one. Each part is compared
# as a number, so 15.10 is newer than 15.9
sub newer {
	my @new = split(/\./,shift);
	my @old = split(/\./,shift);
	while (@new or @old) {
		my $new = shift @new || 0;
		my $old = shift @old || 0;
		if ($new != $old) {return ($new > $old) ? 1 : 0}
	}
	return 0;
}
# end newer
###############################################################################
# start latest
#
# Find the latest version. Returns (version, server) or (undef, error message)
sub latest {
	my $urlget = shift;
	my @errors;
	foreach my $server (&servers) {
		my $url = &url($server,"version");
		my ($status,$text) = $urlget->urlget($url);
		if ($status) {
			$text =~ s/\s+/ /g;
			push @errors, "$url: ".substr($text,0,200);
			next;
		}
		$text =~ s/\s+$//;
		if ($text =~ /\A\d+(?:\.\d+)+\z/) {return ($text,$server)}
		push @errors, "$url: this is not a version number";
	}
	return (undef,join("; ",@errors));
}
# end latest
###############################################################################
# start fetch
#
# Download and unpack a version, and check that it is complete. Returns (object,
# undef) or (undef, error message). The files are deleted with the object
sub fetch {
	my ($class,$urlget,$version,$server) = @_;

	unless (-d $sourcedir) {mkdir ($sourcedir,0755)}
	my $dir = eval {
		local $SIG{__DIE__} = undef;
		File::Temp->newdir("csf-update-XXXXXXXX", DIR => $sourcedir);
	};
	unless (defined $dir) {return (undef,"Unable to create a directory in $sourcedir: $@")}

	my $url = &url($server,"package",$version);
	my $file = "$dir/csf.tgz";
	my ($status,$text) = $urlget->urlget($url,$file);
	if ($status) {
		$text =~ s/\s+/ /g;
		$text =~ s/ \z//;
		return (undef,"Unable to download $url: $text");
	}
	unless (-s $file) {return (undef,"Unable to download $url: the file is empty")}

	mkdir ("$dir/new",0700) or return (undef,"Unable to create $dir/new: $!");
	my ($failed,@output) = &run("tar","-xzf",$file,"-C","$dir/new","--no-same-owner");
	if ($failed) {return (undef,"Unable to unpack the file from $url: $output[0]")}

	my @top = glob("$dir/new/*");
	unless (@top == 1 and -d $top[0] and ! -l $top[0]) {return (undef,"The file from $url does not contain csf")}
	foreach my $name ("install.sh","csf.pl","lfd.pl","version.txt","ConfigServer/Config.pm") {
		unless (-s "$top[0]/$name" and ! -l "$top[0]/$name") {return (undef,"The file from $url is not complete, $name is missing")}
	}
	my ($found) = slurp("$top[0]/version.txt");
	$found =~ s/\s+$//;
	if ($found ne $version) {return (undef,"The file from $url contains version [$found] instead of [$version]")}

	return (bless({dir => $dir, source => $top[0], version => $version}, $class),undef);
}
# end fetch
###############################################################################
# start install
#
# Run the installer of a version from fetch(), and show the output. Returns an
# error message, or nothing if all went well
sub install {
	my $self = shift;
	my $pid = open3(my $childin, my $childout, undef, "sh","-c",'cd "$1" && exec sh install.sh',"sh",$self->{source});
	close ($childin);
	my $completed = 0;
	my $error = "";
	while (my $line = <$childout>) {
		print $line;
		if ($line =~ /^Installation Completed/) {$completed = 1}
		if ($line =~ /^FAILED: (.*)$/) {$error = $1}
	}
	waitpid ($pid, 0);

	my ($installed) = (-e "/etc/csf/version.txt") ? slurp("/etc/csf/version.txt") : "";
	$installed =~ s/\s+$//;
	if ($error ne "") {return $error}
	unless ($completed) {return "The installer stopped before the end"}
	if ($installed ne $self->{version}) {return "The installed version is [$installed] instead of [$self->{version}]"}
	return;
}
# end install
###############################################################################
# start run
#
# Returns (exit status, output lines)
sub run {
	my @command = @_;
	my @output;
	my $status = eval {
		local $SIG{__DIE__} = undef;
		local $SIG{CHLD} = 'DEFAULT';
		my $pid = open3(my $childin, my $childout, undef, @command);
		close ($childin);
		@output = <$childout>;
		waitpid ($pid, 0);
		$?;
	};
	if ($@) {return (1,$@)}
	chomp @output;
	return ($status,@output);
}
# end run
###############################################################################

1;
