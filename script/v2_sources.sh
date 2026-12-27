#!/bin/sh
set -eu
export PYTHONDONTWRITEBYTECODE=1
admin="$(cd "$(dirname "$0")/.." && pwd)"
cd "$(dirname "$0")/../../audit_documentaire_meka"
verify_manifest() {
  (cd "$1" && shasum -a 256 -c SHA256SUMS >/dev/null && echo "$1 $(wc -l < SHA256SUMS) OK")
}
for folder in etape_0 etape_1 etape_2/arbre_maths etape_2/arbre_lecture etape_2/arbre_critique etape_2/catalogue_maths; do
  verify_manifest "$folder"
done
python3 -B etape_1/tools/validate.py
for subject in maths lecture critique; do
  (cd "etape_2/arbre_$subject" && python3 -B tools/verify.py)
done
(cd etape_2/catalogue_maths && python3 -B tools/verify.py --print-manifest | cmp - SHA256SUMS)
# The live Lecture and CT directories also contain unimported grades.
# Check the complete frozen inventories whenever replaying the V2 import.
(cd "$admin" && bin/rails runner - <<'RUBY'
sources = MekaV2::Sources
sources::NAMES.each_key do |subject|
  sources.verify!(subject)
  puts "#{subject} · #{sources.unit_folders(subject).size} unités · #{sources::MANIFESTS.fetch(subject)} OK"
end
RUBY
)

# Historical, wider manuscript checks are separate from the import scope.
if [ "${1:-}" = "--live" ]; then
  verify_manifest etape_2/catalogue_lecture
  verify_manifest etape_2/catalogue_critique
  (cd etape_2/catalogue_lecture && python3 -B tools/verify.py --quick)
  (cd etape_2/catalogue_critique && PYTHONPATH=tools python3 -B -c 'import verify; verify.checksums(); print(verify.verify_pins()); print(verify.check_records()["fixed"])')
fi
