set -e

if [ $# -eq 1 ]; then
	curl -L "http://localhost:30001/?name=$1" -o file_download
	echo "download to file_download"
else
	echo "use - $0 file"
fi
