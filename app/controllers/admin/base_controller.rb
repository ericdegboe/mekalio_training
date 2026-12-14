module Admin
  class BaseController < ApplicationController
    before_action :require_admin_space!
    layout "admin"
  end
end
