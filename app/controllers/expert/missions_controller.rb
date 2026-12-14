module Expert
  class MissionsController < BaseController
    before_action :load_active_assignment, only: %i[show submit_review]

    def index
      @assignments = current_user.mission_assignments
        .includes(mission: [ :notion, :additional_notions, :blind_duel ])
        .joins(:mission)
        .where(missions: { status: "active" })
        .order("missions.position ASC, mission_assignments.id ASC")

      @next_assignment = @assignments.find { |a| a.status != "completed" } || @assignments.first
      @submitted_count = current_user.teacher_reviews.entered_by_reviewer.submitted.count
      @week_count = current_user.teacher_reviews.entered_by_reviewer.submitted.where("submitted_at >= ?", 7.days.ago).count
      @total_assigned_items = @assignments.sum(:total_items_count)
      @completion_pct = @total_assigned_items > 0 ? ((@assignments.sum(:completed_items_count).to_f / @total_assigned_items) * 100).round : 0
      @recent_reviews = current_user.teacher_reviews.entered_by_reviewer.submitted.includes(:mission, :exercise, :blind_duel_item).order(submitted_at: :desc).limit(4)
    end

    def show
      if @items.empty?
        return redirect_to expert_root_path, alert: "Cette mission ne contient aucun item pour l’instant."
      end

      @reviews_by_key = @assignment.teacher_reviews.entered_by_reviewer.index_by(&:item_key)
      @index = if params[:index].present?
                 params[:index].to_i.clamp(0, @items.size - 1)
               else
                 first_pending = @items.index { |it| !@reviews_by_key[@mission.item_key_for(it)]&.submitted? }
                 first_pending || 0
               end

      @current_item = @items[@index]
      @current_key = @mission.item_key_for(@current_item)
      @review = @reviews_by_key[@current_key] || TeacherReview.new(payload: {})
      @review = TeacherReview.new(payload: {}) if demo_sample?(@review)
      if @review.submitted? && @review.reviewed_content.blank?
        return render "historical_review", layout: "focused"
      end
      @content = @review.reviewed_content.presence || TeacherReviewContent.for(@current_item)
      @review_token = TeacherReviewContent.form_token(@assignment, @current_key, @content)
      @blind_candidates = @content.dig("duel_item", "candidates")
      @blind_flags = TeacherReviewSubmission::FLAGS
      render layout: "focused"
    end

    def submit_review
      idx = Integer(params[:index].to_s, exception: false)
      item = @items[idx] if idx && idx >= 0
      raise ActiveRecord::RecordNotFound unless item
      key = @mission.item_key_for(item)

      @assignment.with_lock do
        if @mission.blind_duel
          @mission.blind_duel.lock!
          raise TeacherReviewSubmission::Invalid, "Cette comparaison est clôturée." unless @mission.blind_duel.status == "open"
        end
        review = @assignment.teacher_reviews.find_or_initialize_by(item_key: key)
        content = review.reviewed_content.presence || TeacherReviewContent.for(item)
        token = TeacherReviewContent.form_token(@assignment, key, content)
        unless ActiveSupport::SecurityUtils.secure_compare(params[:review_token].to_s, token)
          raise TeacherReviewSubmission::Invalid, "Le contenu a changé ou le formulaire a expiré. Relis la situation avant de noter."
        end
        # A repeat POST, including a double click, must never replace the first recorded judgment.
        unless review.submitted? && !demo_sample?(review)
          review.assign_attributes(payload: {}, status: "draft", submitted_at: nil) if demo_sample?(review)
          review.assign_attributes(mission: @mission, user: current_user, origin: current_user.review_origin)
          TeacherReviewSubmission.new(review, content, params).save!(item)
          @assignment.recalculate_progress!
        end
        if review.submitted?
          redirect_after_submit(idx)
        else
          redirect_to expert_mission_path(@mission, index: idx), notice: "Tes mots sont verrouillés. Tu peux comparer les aides."
        end
      end
    rescue TeacherReviewSubmission::Invalid => e
      redirect_to expert_mission_path(@mission, index: idx), alert: e.message
    end

    def history
      @reviews = current_user.teacher_reviews.entered_by_reviewer
        .submitted
        .includes(:mission, :exercise, :training_example, :blind_duel_item, :exported_to_dataset)
        .order(submitted_at: :desc)
    end

    def guidelines
      @notion = Notion.find_by(code: "M01") || Notion.find_by(code: "N01") || Notion.first
    end

    private

    def load_active_assignment
      @assignment = current_user.mission_assignments.includes(mission: :notion)
        .joins(:mission).where(missions: { status: "active" }).find_by!(mission_id: params[:id])
      @mission = @assignment.mission
      @items = @mission.ordered_target_items(include_documents: false)
      unless @mission.supports_teacher_review?(@items)
        redirect_to expert_root_path, alert: "Cette comparaison est clôturée ou son format ne permet pas la notation A/B."
      end
    end

    def demo_sample?(review)
      review.origin == "demo" && review.submitted? && review.reviewed_content.nil?
    end

    def redirect_after_submit(current_index)
      submitted = @assignment.teacher_reviews.submitted.entered_by_reviewer.pluck(:item_key).to_set
      pending = @items.each_index.reject { |index| submitted.include?(@mission.item_key_for(@items[index])) }
      next_index = pending.find { |index| index > current_index } || pending.first
      if next_index
        redirect_to expert_mission_path(@mission, index: next_index), notice: "Avis enregistré."
      else
        redirect_to expert_root_path, notice: "Avis enregistré. Mission terminée — merci !"
      end
    end
  end
end
