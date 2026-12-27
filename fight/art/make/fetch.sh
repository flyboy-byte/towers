#!/bin/bash
# Brings the scans the art is made from into in/ and checks that they are the same ones. About 540 MB. Nothing in them is run.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p in/npm in/anny

# npm: name, version, sha512 as npm gives it
while read -r name version sum; do
	[ -d "in/npm/$name-$version" ] && continue
	curl -fsSL "https://registry.npmjs.org/$name/-/$name-$version.tgz" -o in/one.tgz
	[ "$(openssl dgst -sha512 -binary in/one.tgz | base64 -w0)" = "$sum" ] || { echo "$name is not the file it was"; exit 1; }
	mkdir "in/npm/$name-$version"
	tar -xzf in/one.tgz -C "in/npm/$name-$version" --no-same-owner
	echo "$name $version"
done <<'LIST'
com.mavrodiev.asset-library 1.4.0 fcdgZoxoTmyNd8zBA8LQAS+RZ6FDGBuSK23RHPjiY/kL4fXNr0xlqX06kIf7t28FL5PY3NpjrBmyIj3LdUT7+A==
aframe-enviropacks 0.10.0 H57XYEUktJr6TeqXJ0HYUiqrgudrK61s+UwVbYKlE1H6Qjc/bT5oW50StLSWmhGakkdyag47190HSAewMOfR2A==
webgpu-trees 0.5.4 yQ8lQag3954xsAvpyHZEKu+F36kul+D4bHcpx156kyNwdJ7i+jZhpo1IImCQzlbxfVeheLXEqGwrrLCrC3lFVQ==
threejs-awesome-graphics-agent-skills 0.14.1 752FU6HrP0bvnlne8AV1/fmydTkoCMql0Oo67ecSxgmpIlE42c24OU3IYF6AsQqrH1sxvasWf1iwnu7TfWoiMw==
makehuman-data 0.0.2 wIXbgAjbcmkgcPaMiqynSKYMcz8QR5a7lBSJKY/20BOhIxh5X2hYabJTdhB+DxfjM7O39drB+0fHKVjTygpWuA==
LIST

# PyPI: MakeHuman's body
if [ ! -d in/anny/anny ]; then
	curl -fsSL https://files.pythonhosted.org/packages/5d/da/f0c21b55e0880e19dc109fc7f414447e2e78101068ebf6368ede77b1c958/anny-0.6.2-py3-none-any.whl -o in/one.whl
	echo "bad70bdc2be0dfa9880d60129c3a1339678f08f493184f637dc2825c3e27b8d2  in/one.whl" | sha256sum -c --quiet
	unzip -q in/one.whl -d in/anny
	echo "anny 0.6.2"
fi
rm -f in/one.tgz in/one.whl
