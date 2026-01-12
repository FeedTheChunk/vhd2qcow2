#!/usr/bin/env bash

# Script has been updated to convert any valid/supported Virtual Machine Disk
# to a qcow2 file format.
#
# VHD2QCOW2 file conversion
# https://docs.openstack.org/image-guide/convert-images.html

# Fail on errors and on pipeline failures (avoid -u because color/constants may be unset)
set -e -o pipefail

print_header() {
	echo
	echo "****************************************"
	echo "**   VHD to QCOW2 Conversion Script   **"
	echo "****************************************"
	echo
}

usage() {
	local prog=${0##*/}
	cat <<-EOF
		Usage: $prog [options] <source> <destination.qcow2>

		Convert any valid supported virtual machine disk to a QCOW2 image.

		Options
		  -h          prints this message and exits
		  -f          force overwrite of destination file if it exists
		  -p          show qemu-img progress bar during conversion

		List of supported file formats:^
		-------------------------------
		raw      The simple raw disk image format. It is easily exportable to 
		         other emulators and is often recommended for performance with 
		         running VMs.
		qcow2    The QEMU Copy-On-Write format. It is a versatile format 
		         offering smaller images, optional encryption, compression, 
		         and support for multiple VM snapshots.
		vdi      The VirtualBox Disk Image format.
		vhd/vpc  The older Virtual Hard Disk format used by Hyper-V and older 
		         Microsoft virtualization products. Note that vpc is used as 
		         the argument for the -f and -O options.
		vhdx     The newer Virtual Hard Disk vhd format.
		vmdk     The VMware Virtual Machine Disk format.
		qed      QEMU enhanced disk format.
		qcow     The older QEMU image format, supported for compatibility reasons.
		cow      User Mode Linux Copy On Write format, also supported for compatibility. 

		^ Not all file formats have been tested to work. vdi/vhd/vhdx files have 
		  been tested to work.
	EOF
} 

convert() {
	local src=$1
	local des=$2
	local progress_flag=""
	if [[ ${PROGRESS:-0} -eq 1 ]]; then
		progress_flag="-p"
	fi
	# -f flag is not necessary.  convert will prob src to determine format
	# qemu-img convert ${progress_flag} -f vpc -O qcow2 "${src}" "${des}"
	qemu-img convert ${progress_flag} -O qcow2 "${src}" "${des}"

}

main() {
	local opt OPTIND OPTARG
	local FORCE=0
	local PROGRESS=0

	# Did the user pass any args
	if (($# == 0)); then
		usage
		exit 1
	fi

	# Parse options
	while getopts 'hfp' opt; do
		case "$opt" in
		h)
			usage
			return 0
			;;
		f)
			FORCE=1
			;;
		p)
			PROGRESS=1
			;;
		*)
			usage >&2
			return 1
			;;
		esac
	done
	shift "$((OPTIND - 1))"

	local src=${1:-}
	local des=${2:-}

	# 1. Ensure qemu-img is installed/available
	if ! command -v qemu-img >/dev/null 2>&1; then
		echo -e "${BRED}error: qemu-img not found. Install qemu-img (qemu-utils).${COLOR_OFF}"
		return 1
	fi

	# 2. Ensure source and destination arguments are present
	if [[ -z "$src" || -z "$des" ]]; then
		echo -e "${BRED}error: source and destination must be provided.${COLOR_OFF}"
		usage >&2
		return 1
	fi

	# 3. Check if the source file format is supported
	case "${src##*.}" in
		raw | vdi | vdi | vhdx | vmdk | qed | qcow | cow) ;;
		*)
			echo -e "${BRED}${src} is not a valid/supported Virtual Machine disk.${COLOR_OFF}"
			return 1
			;;
	esac

	# 4 Check the destination has a qcow2 extension
	if [[ "${des##*.}" != "qcow2" ]]; then
		echo -e "${BRED}${des} is not a valid qcow2 destination.${COLOR_OFF}"
		return 1
	fi

	# 5. Ensure source file exists and is readable
	if [[ ! -f "${src}" ]]; then
		echo -e "${BRED}error: Source file ${src} does not exist.${COLOR_OFF}"
		return 1
	fi

	# 6. If destination exists, ask for confirmation unless forced
	if [[ -e "${des}" && ${FORCE} -ne 1 ]]; then
		# If we're not attached to a TTY, fail rather than blocking
		if [[ ! -t 0 ]]; then
			echo -e "${BRED}error: Destination ${des} already exists; run with -f to overwrite.${COLOR_OFF}"
			return 1
		fi

		read -r -p "Destination ${des} exists. Overwrite? [y/N] " _reply
		case "${_reply}" in
			[Yy]* ) rm -f "${des}" ;; 
			* ) echo -e "${BRED}Aborted.${COLOR_OFF}"; return 1 ;;
		esac
	fi
	# 7. Convert the file
	if convert "${src}" "${des}"; then
		echo -e "${GREEN}Conversion completed: ${des}${COLOR_OFF}"
	else
		echo -e "${BRED}Conversion failed.${COLOR_OFF}"
		return 1
	fi
}

print_header
main "$@"



