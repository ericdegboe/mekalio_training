require "digest"
require "find"
require "tempfile"

module Research
  # A private directory, never served by Rails. The checksum index covers every file.
  class Archive
    class Error < StandardError; end
    INDEX = "SHA256SUMS"
    CODE = /[A-Za-z0-9][A-Za-z0-9_.-]*/
    PATH = %r{\A(?:hypotheses/H\d{3,}/(?:hypothesis\.json|plan\.json|README\.md|findings\.md|runs/#{CODE}/.+)|(?:datasets|models)/#{CODE}/.+)\z}
    EXTENSIONS = %w[.json .jsonl .md .py .ipynb .safetensors .jinja .txt .html .zip].freeze

    attr_reader :root

    def initialize(root)
      @root = Pathname(root).expand_path
      @changes = {}
      @new_dirs = []
    end

    def self.check_path!(name)
      unless PATH.match?(name) && name.split("/").all? { |part| /\A[A-Za-z0-9_][A-Za-z0-9_.-]*\z/.match?(part) } &&
          EXTENSIONS.include?(File.extname(name))
        raise Error, "Chemin non portable ou fichier interdit dans l’archive."
      end
    end

    def verify!
      raise Error, "Archive manquante ou lien symbolique." unless root.directory? && !root.symlink?
      index = root.join(INDEX)
      raise Error, "Manifeste SHA256SUMS absent." unless index.file? && !index.symlink?
      @hashes = {}
      index.each_line do |line|
        digest, name = line.chomp.split("  ", 2)
        raise Error, "Index incorrect." unless name && /\A[a-f0-9]{64}\z/.match?(digest) && !hashes.key?(name)
        self.class.check_path!(name)
        hashes[name] = digest
      end
      found = 0
      root.find do |path|
        raise Error, "Lien symbolique interdit." if path.symlink?
        next if path.directory? || path == index || path.basename.to_s == ".DS_Store"
        name = path.relative_path_from(root).to_s
        raise Error, "Fichier inattendu ou altéré · #{name}" unless path.file? && hashes[name] == Digest::SHA256.file(path).hexdigest
        found += 1
      end
      raise Error, "Archive vide ou incomplète." unless found.positive? && found == hashes.size
      self
    end

    def hashes = @hashes ||= {}

    def export!(destination)
      target = Pathname(destination).expand_path
      raise Error, "Choisir un dossier neuf hors du registre." if target.exist? || target.to_s.start_with?(root.to_s + "/")
      verify!
      target.mkpath
      target.chmod(0o700)
      (hashes.keys + [INDEX]).each do |name|
        file = target.join(name)
        file.dirname.mkpath
        FileUtils.copy_file(root.join(name), file)
      end
      self.class.new(target).verify!
    end

    def merge!(source, replace: [])
      source.hashes.each do |name, digest|
        next if hashes[name] == digest
        raise Error, "Fichier déjà archivé sous une autre empreinte · #{name}" if hashes.key?(name) && !replace.include?(name)
        install(name) { |io| IO.copy_stream(source.root.join(name), io) }
        raise Error, "Empreinte modifiée en cours de transfert." unless hashes[name] == digest
      end
    end

    def write(name, content)
      return if hashes[name] == Digest::SHA256.hexdigest(content)
      install(name) { |io| io.write(content) }
    end

    # Lock writers across processes. Undo any files already installed on a SQL or I/O error.
    def transaction
      unless root.exist?
        root.mkpath
        root.chmod(0o700)
      end
      raise Error, "Racine d’archive invalide." if root.symlink?
      File.open(root) do |dir|
        dir.flock(File::LOCK_EX)
        @changes.clear
        @new_dirs.clear
        @hashes = {}
        verify! if root.find.any? { |path| path.symlink? || (!path.directory? && path.basename.to_s != ".DS_Store") }
        result = nil
        begin
          committed = ApplicationRecord.transaction(requires_new: true) do
            result = yield
            write(INDEX, hashes.sort.map { |name, digest| "#{digest}  #{name}\n" }.join) if @changes.any?
            true
          end
        ensure
          unless committed
            @changes.reverse_each do |path, previous|
              previous ? path.binwrite(previous) : FileUtils.rm_f(path)
            end
            @new_dirs.reverse_each { |path| path.rmdir if path.directory? && path.empty? }
          end
        end
        result if committed
      end
    end

    private

    def install(name)
      self.class.check_path!(name) unless name == INDEX
      path = root.join(name)
      unless path.dirname.directory?
        @new_dirs.concat(path.dirname.ascend.take_while { |dir| !dir.exist? }.reverse)
        path.dirname.mkpath
      end
      @changes[path] = path.file? ? path.binread : nil unless @changes.key?(path)
      Tempfile.create("write", path.dirname) do |io|
        io.binmode
        yield io
        io.flush
        io.fsync
        File.rename(io.path, path)
      end
      hashes[name] = Digest::SHA256.file(path).hexdigest unless name == INDEX
    end
  end
end
