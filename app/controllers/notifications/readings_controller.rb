class Notifications::ReadingsController < ApplicationController
  def create
    notification = Current.user.notifications.find(params[:notification_id])
    notification.read

    redirect_to notification.import, status: :see_other
  end
end
