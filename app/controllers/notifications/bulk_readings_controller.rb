class Notifications::BulkReadingsController < ApplicationController
  def create
    Current.user.notifications.where(id: params[:notification_ids]).read_all
    @bell = NotificationBell.new(Current.user).locals

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back_or_to root_path, status: :see_other }
    end
  end
end
