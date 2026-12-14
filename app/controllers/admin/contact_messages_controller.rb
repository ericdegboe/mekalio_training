module Admin
  class ContactMessagesController < BaseController
    PAGE_SIZE = 25

    def index
      return redirect_to admin_root_path unless current_user.admin?

      @page = params[:page].to_i.clamp(1, 1_000_000)
      messages = ContactMessage.order(id: :desc).offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
      @has_more = messages.size > PAGE_SIZE
      @messages = messages.first(PAGE_SIZE)
    end
  end
end
