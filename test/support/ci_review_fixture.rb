require "tmpdir"

# Exercise the real signed-file resolver with isolated local files. Never
# replace Sources.catalogue globally or depend on a live root manifest.
module CiReviewFixture
  def with_ci_archive
    Dir.mktmpdir("ci-review-", Rails.root.join("tmp")) do |directory|
      root = Pathname(directory)
      name = "units/M-CI-N01/pedagogy.json"
      path = root.join(name)
      path.dirname.mkpath
      path.write("new edition")
      root.join("SHA256SUMS").write("unrelated new root manifest")
      yield root, name, Digest::SHA256.hexdigest("CI")
    end
  end
end
