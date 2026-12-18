# frozen_string_literal: true

class Admin::CiJournalController < Admin::BaseController
  include Ci::JournalController::Listing
  layout "ci"

  def index
    return head :forbidden unless current_user.admin?
    show_journal(Ci::Child.all, admin: true)
  end
end
