class ActivitiesController < ApplicationController
  before_action :require_login
  before_action :set_activity, only: [:show, :edit, :update, :destroy]

  def index
    @per_page = params[:per_page] || 20

    @activities = Activity.all.paginate(page: params[:page], per_page: @per_page)
  end

  def new
    @activity = Activity.new
  end

  def create
    @activity = Activity.new(activity_params)
    if @activity.save
      flash[:notice] = "活动创建成功！"
      redirect_to :activities
    else
      flash.now[:alert] = "活动创建失败：#{@activity.errors.full_messages.join(', ')}"
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @activity.update!(activity_params)
      redirect_to :activities, notice: '活动内容更新成功。'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @activity.destroy
    redirect_to :activities, notice: '删除成功。'
  end

  private
  def set_activity
    @activity = Activity.find params[:id]
  end
  def activity_params
    params.require(:activity).permit(
      :content, :link_img, :start_date, :deatline_date, :banner_img
    )
  end
end
