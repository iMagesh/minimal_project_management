class UsersController < ApplicationController
  def index
    @users = User.includes(:projects).order(:id)
  end

  def show
    @user = User.includes(:projects, :created_projects, :assigned_tasks).find(params[:id])
  end

  def new
    @user = User.new(role: "member")
  end

  def create
    @user = User.new(user_params)
    if @user.save
      respond_to do |format|
        format.html { redirect_to @user, notice: "User '#{@user.name}' was created." }
        format.json { render json: @user, status: :created, location: user_url(@user) }
      end
    else
      flash.now[:alert] = @user.errors.full_messages.to_sentence
      respond_to do |format|
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: { errors: @user.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  private

  def user_params
    params.require(:user).permit(:name, :email, :role)
  end
end
