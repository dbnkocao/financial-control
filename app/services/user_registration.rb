class UserRegistration
  def initialize(user, defaults: DefaultCategories.new)
    @user = user
    @defaults = defaults
  end

  def save
    ActiveRecord::Base.transaction do
      if @user.save
        @defaults.create_for(@user)
        true
      else
        false
      end
    end
  end
end
