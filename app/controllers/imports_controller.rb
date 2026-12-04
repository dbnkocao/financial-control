class ImportsController < ApplicationController
  before_action :set_import, only: %i[ show destroy ]

  def index
    @imports = Current.user.imports.includes(:account).newest_first.page(params[:page])
  end

  def new
    @import = Import.new
    set_form_options
  end

  def create
    @import = Current.user.imports.new(import_attributes)

    if @import.save
      ImportJob.perform_later(@import)
      redirect_to imports_path, notice: "Importação recebida. Ela será processada em segundo plano."
    else
      set_form_options
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  def destroy
    if @import.deletable?
      @import.destroy!
      NotificationBell.new(Current.user).broadcast
      redirect_to imports_path, notice: "Importação apagada", status: :see_other
    else
      redirect_to @import, alert: "Aguarde o processamento terminar", status: :see_other
    end
  end

  private
    def set_import
      @import = Current.user.imports.find(params[:id])
    end

    def set_form_options
      @accounts = Current.user.accounts.alphabetically
      @new_account_offered = ImportFormats::Generation.available? || !@import.new_account_name.nil?
    end

    def import_attributes
      if import_params.key?(:new_account_name)
        { file: import_params[:file], new_account_name: import_params[:new_account_name] }
      else
        { file: import_params[:file], account: Current.user.accounts.find(import_params[:account_id]) }
      end
    end

    def import_params
      params.expect(import: [ :account_id, :new_account_name, :file ])
    end
end
