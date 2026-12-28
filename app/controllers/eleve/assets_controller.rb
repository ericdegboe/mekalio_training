module Eleve
  class AssetsController < BaseController
    def show
      catalogue = MekaV2::SatinLibrary.open
      entry = catalogue.asset(params[:slug])
      return head :not_found unless entry && (file = catalogue.file(entry)).file?

      send_file file, type: "image/png", disposition: "inline"
    end
  end
end
