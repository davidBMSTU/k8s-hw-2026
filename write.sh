set -e

if [ $# -eq 1 ]; then
	curl -X POST "http://localhost:30001/?name=$1" -F "file=@$1"
	echo
else
	echo "use - $0 file"
fi
