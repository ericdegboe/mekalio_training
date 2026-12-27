require "open3"

module MekaV2
  class SourcePreview
    ROOT = Rails.root.parent.join("Documents externe")
    # Four individually authorized inventory entries, never the whole collection.
    EXCEPTIONS = {
      "d79a96192e610210114f31fd80cd65c3d04a730af5bf3c6bede895e44e833104" => "audit_documentaire_meka/collecte/FR/2026-CE2-intervention-problemes.pdf",
      "e210d428504ce4f8948116950bd21f5a9842da4af023577c2e6aecab26f1396b" => "audit_documentaire_meka/collecte/CA/on_monav_math.pdf",
      "8f031cfa9dd4c07870bcf56466db13ab4515c80e2826ac355ef271ec389679e9" => "audit_documentaire_meka/collecte/CA/qc_allo_sous.pdf",
      "6c3a654f9a3a39f6960cf8d889fb1d310e1a4ce87bad67ae0c26792a95924859" => "audit_documentaire_meka/collecte/CA/qc_allo_add.pdf"
    }.freeze
    PNG = "\x89PNG\r\n\x1a\n".b.freeze

    def self.render(sha, page)
      doc = ReviewSources.index.authorized_document(sha, page)
      return unless doc
      # Feed Poppler the bytes that were hashed. It never reopens a pathname
      # and it writes no preview to disk, including on a failed conversion.
      pdf = verified_bytes(doc)
      return unless pdf
      png, _, status = Open3.capture3("pdftoppm", "-f", page.to_s, "-l", page.to_s,
        "-singlefile", "-scale-to", "1200", "-png", "-", stdin_data: pdf, binmode: true)
      png if status.success? && png.start_with?(PNG)
    rescue SystemCallError, IOError
      nil
    end

    def self.verified_bytes(doc)
      doc.fetch("paths").each do |name|
        next unless File.extname(name).downcase == ".pdf"
        exact = EXCEPTIONS[doc.fetch("sha256")] == name
        next unless exact || (name.start_with?("Documents externe/") && !ROOT.symlink?)
        file = Rails.root.parent.join(name).realpath
        if exact
          next unless file == Rails.root.parent.realpath.join(name)
        else
          next unless file.to_s.start_with?("#{ROOT.realpath}/")
        end
        next unless file.file? && file.size == doc.fetch("bytes")
        data = file.binread
        return data if Digest::SHA256.hexdigest(data) == doc.fetch("sha256")
      rescue Errno::ENOENT, Errno::EACCES, Errno::ELOOP
        next
      end
      nil
    end
    private_class_method :verified_bytes
  end
end
