class UserRegistration
  def initialize(user, defaults: DefaultCategories.new, import_formats: DefaultImportFormats.new)
    @user = user
    @defaults = defaults
    @import_formats = import_formats
  end

  def save
    ActiveRecord::Base.transaction do
      if @user.save
        @defaults.create_for(@user)
        @import_formats.create_for(@user)
        true
      else
        false
      end
    end
  end
end
