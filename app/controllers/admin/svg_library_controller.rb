module Admin
  class SvgLibraryController < BaseController
    before_action :load_inventory, only: %i[index show image satin_show]
    before_action :load_satin_catalogue, except: :image

    def index
      @filters = params.permit(:grade, :subject, :q, :exercise, :category, :coverage).to_h.compact_blank
      return unless @inventory&.current?

      @filters.delete("category") unless MekaV2::SvgLibrary::CATEGORIES.key?(@filters["category"])
      @filters.delete("coverage") unless %w[covered remaining].include?(@filters["coverage"])
      @filters.delete("coverage") if @filters["category"].present? && @filters["category"] != "objets"
      object_ids = @inventory.object_ids
      @covered_objects = object_ids.select { |id| @satin_catalogue.covered_svg?(id) }.to_set
      @object_count = object_ids.size
      matches = @inventory.search(grade: @filters["grade"], subject: @filters["subject"],
        query: @filters["q"].to_s.first(150), exercise: @filters["exercise"], category: @filters["category"])
      if @filters["coverage"]
        covered = @filters.fetch("coverage") == "covered"
        matches.select! do |entry, _|
          entry.fetch("category") == "objets" && @covered_objects.include?(entry.fetch("id")) == covered
        end
      end
      @total = matches.size
      @pages = [1, @total.fdiv(MekaV2::SvgLibrary::PER_PAGE).ceil].max
      @page = params[:page].to_i.clamp(1, @pages)
      @entries = matches.slice((@page - 1) * MekaV2::SvgLibrary::PER_PAGE, MekaV2::SvgLibrary::PER_PAGE)
    end

    def show
      @entry = current_entry
      svg_id = @entry.fetch("id")
      @satin_entry = @satin_catalogue.for_svg(svg_id)
      @portrait_pair = @satin_catalogue.portrait_pair_for_svg(svg_id)
      @satin_associations = @satin_catalogue.associations_for_svg(svg_id).excluding(@satin_entry, *@portrait_pair)
      references = @inventory.references(@entry)
      @total = references.size
      @pages = [1, @total.fdiv(MekaV2::SvgLibrary::PER_PAGE).ceil].max
      @page = params[:page].to_i.clamp(1, @pages)
      @references = references.slice((@page - 1) * MekaV2::SvgLibrary::PER_PAGE, MekaV2::SvgLibrary::PER_PAGE)
    end

    def image
      id = params[:id]
      path = @inventory.file(id) if @inventory&.asset(id) && @inventory.current?
      return head :not_found unless path&.file?

      response.headers["Content-Security-Policy"] = "sandbox; default-src 'none'; style-src 'unsafe-inline'; img-src data:"
      response.headers["X-Content-Type-Options"] = "nosniff"
      send_file path, type: "image/svg+xml", disposition: "inline", filename: "dessin.svg"
    end

    def satin
      @filters = params.permit(:wave, :family, :q).to_h.compact_blank
      @wave_options = @satin_catalogue.waves.map { |wave| [wave.fetch("label"), wave.fetch("id")] }
      @family_options = @satin_catalogue.sections.map { |section| [section.fetch("label"), section.fetch("id")] }
      @sections = @satin_catalogue.search(wave: @filters["wave"], family: @filters["family"],
        query: @filters["q"].to_s.first(150))
    end

    def satin_show
      @satin_entry = @satin_catalogue.asset(params[:slug]) || raise(ActiveRecord::RecordNotFound)
      sections = @satin_catalogue.sections
      @section = sections.find { |section| section.fetch("id") == params[:family] } ||
        sections.find { |section| section.fetch("id") == @satin_entry.fetch("family") }
      @comparison = @section&.fetch("comparisons")&.find do |group|
        group.fetch("id") == params[:comparison] &&
          group.fetch("items").any? { |item| item.fetch("id") == @satin_entry.fetch("id") }
      end
      @satin_sources = {}
      @satin_exercises = []
      if @inventory&.current?
        ids = @comparison ? @comparison.fetch("items").pluck("id") : [@satin_entry.fetch("id")]
        @satin_sources = ids.index_with do |id|
          @satin_catalogue.svg_ids(id).filter_map { |svg_id| @inventory.asset(svg_id) }
        end
        exercise_codes = @satin_entry.fetch("exercises", []).to_set
        if exercise_codes.any?
          @satin_exercises = @inventory.data.fetch("exercises").filter_map do |id, exercise|
            exercise.merge("id" => id) if exercise_codes.include?(exercise.fetch("code"))
          end
        end
      end
    end

    def satin_image
      entry = @satin_catalogue.asset(params[:slug])
      path = @satin_catalogue.file(entry) if entry
      return head :not_found unless path&.file?

      stat = path.stat
      return unless stale?(etag: [entry.fetch("id"), stat.mtime, stat.size], last_modified: stat.mtime)

      response.headers["X-Content-Type-Options"] = "nosniff"
      send_file path, type: "image/png", disposition: "inline", filename: "#{entry.fetch('id')}.png"
    end

    private

    def load_satin_catalogue
      @satin_catalogue = MekaV2::SatinLibrary.open
    end

    def load_inventory
      response.headers["Cache-Control"] = "private, no-store"
      @inventory = MekaV2::SvgLibrary.open
    end

    def current_entry
      entry = @inventory.asset(params[:id]) if @inventory&.current?
      entry || raise(ActiveRecord::RecordNotFound)
    end
  end
end
