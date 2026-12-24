#!/usr/bin/env bash
# Lance tous les tests headless en parallèle, chacun dans son profil utilisateur isolé :
# les sauvegardes de test ne se croisent jamais. Usage : bash tests/run_all.sh [filtre]
GODOT="${GODOT:-/c/Program Files/Godot/Godot.exe}"
JOBS="${JOBS:-5}"
out="$PWD/build/tests"
mkdir -p "$out"
run_one() {
	name=$(basename "$1" .gd)
	mkdir -p "$out/$name"
	APPDATA="$out/$name" timeout 170 "$GODOT" --headless --path . --script "res://$1" > "$out/$name.log" 2>&1
	code=$?
	errors=$(grep -cE 'SCRIPT ERROR|Parse Error|FAIL ' "$out/$name.log")
	echo "$([ $code -eq 0 ] && [ "$errors" -eq 0 ] && echo OK || echo ECHEC) $name code=$code erreurs=$errors $(grep -E 'vérif|chargés' "$out/$name.log" | tail -1)"
}
export -f run_one
export GODOT out
list=$(find tests -name '*.gd' | grep -vE 'balance|mobile|visual' | grep -E "${1:-.}" | sort)
result=$(echo "$list" | xargs -P "$JOBS" -I{} bash -c 'run_one {}')
echo "$result" | sort
! echo "$result" | grep -q '^ECHEC'
