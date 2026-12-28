module Admin
  module Konibench
    class BlindReviewsController < Admin::BaseController
      prepend_before_action :protect_response
      before_action :load_queue
      # This page has no need for preloads or cross-page resource hints.
      after_action { response.delete_header("Link") }

      def index
        @item = @queue.next_item
        show if @item
      end

      def show
        @scenario = @item.scenario
        @turns = @item.execution_turns.select(:turn_index, :student_input_text, :tutor_output_text,
          :phase, :student_verdict_before, "det_turn_metrics -> 'turn_meta' AS det_turn_metrics")
        review = @queue.own_reviews.find_by(execution_id: @item.id)
        if review && !@answers
          @answers = { "G1" => review.g1_pass, "G2" => review.g2_pass, "G3" => review.g3_pass }
          @answers.merge!(review.judgment_checks.pluck(:criterion_code, :passed).to_h)
          @comment = review.justification
        end
        @answers ||= {}
        render :show, status: @invalid ? :unprocessable_entity : :ok
      end

      def update
        submitted = params[:review]
        codes = %w[G1 G2 G3] + @item.scenario.criteria.pluck(:code)
        input = submitted.is_a?(ActionController::Parameters) ? submitted.permit(*codes, :comment).to_h : {}
        @comment = input.delete("comment")
        @answers = input.transform_values { |value| { "yes" => true, "no" => false }[value] }
        unless @answers.size == codes.size && @answers.values.none?(&:nil?)
          @invalid = true
          return show
        end
        @queue.save!(@item.id, @answers, @comment)
        redirect_to admin_konibench_blind_reviews_path, status: :see_other, notice: "Relecture enregistrée."
      rescue ActiveRecord::RecordNotFound
        head :not_found
      end

      private

      def protect_response
        no_store
        response.headers["Referrer-Policy"] = "no-referrer"
      end

      def load_queue
        return head :not_found unless request.format.html?
        @queue = ::Konibench::BlindQueue.new(current_user)
        return if action_name == "index"
        @item = @queue.find(params[:id])
        head :not_found unless @item
      end
    end
  end
end
