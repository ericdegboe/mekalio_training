module Admin
  class DialoguesController < BaseController
    def index
      @dialogues = SimulatedDialogue.includes(:notion, :exercise, :training_examples).order(:code)
    end

    def show
      @dialogue = SimulatedDialogue.includes(:notion, :exercise, training_examples: :dataset_version).find(params[:id])
    end
  end
end
