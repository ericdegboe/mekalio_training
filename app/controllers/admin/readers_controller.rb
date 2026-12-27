module Admin
  class ReadersController < BaseController
    before_action :private_response

    def show
      unit = MekaV2::Curriculum.active.where(id: Lesson.select(:curriculum_unit_id)).find(params[:id])
      return head :not_found unless MekaV2::SealedReader.available?(unit)

      response.headers["Content-Security-Policy"] = "sandbox allow-scripts; default-src 'none'; " \
        "script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; font-src data:; frame-ancestors 'self'; form-action 'none'"
      theme = params[:theme] == "dark" ? "dark" : "light"
      exercise = Exercise.where(curriculum_unit_id: unit.id, role: "LEARNING").find_by(id: params[:exercise]) if params[:exercise]
      render html: MekaV2::SealedReader.document(unit, theme: theme, exercise: exercise).html_safe, layout: false
    rescue MekaV2::Sources::Unavailable, SystemCallError => error
      Rails.logger.warn("Lecteur scellé indisponible · #{error.message}")
      render html: "Le lecteur scellé est indisponible pour cette fiche.", layout: false, status: :not_found
    end

    def drawing
      exercise = Exercise.joins(:lesson).where(curriculum_unit_id: MekaV2::Curriculum.active.select(:id)).find(params[:id])
      send_drawing(MekaV2::SealedReader.reading_svg(exercise), exercise: exercise)
    end

    def unit_drawing
      unit = MekaV2::Curriculum.active.where(id: Lesson.select(:curriculum_unit_id)).find(params[:id])
      send_drawing(MekaV2::SealedReader.reading_unit_cards(unit)[params[:card]])
    end

    private

    def send_drawing(path, exercise: nil)
      return head :not_found unless path

      response.headers["Content-Security-Policy"] = "sandbox; default-src 'none'; style-src 'unsafe-inline'; img-src data:"
      source = MekaV2::Sources.read(path)
      source = MekaV2::ReadingSatin.render(source, exercise.curriculum_unit.code) if exercise
      send_data source, type: "image/svg+xml", disposition: "inline", filename: "planche.svg"
    rescue MekaV2::Sources::Unavailable, SystemCallError => error
      Rails.logger.warn("Planche scellée indisponible · #{error.message}")
      head :not_found
    end

    def private_response
      response.headers["Cache-Control"] = "private, no-store"
      response.headers["X-Content-Type-Options"] = "nosniff"
      response.headers["Cross-Origin-Resource-Policy"] = "same-origin"
      response.headers["X-Robots-Tag"] = "noindex, noarchive"
    end
  end
end
