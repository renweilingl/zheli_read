class ActivitiesController < ApplicationController
  before_action :require_login
  before_action :set_activity, only: [:show, :edit, :update, :destroy, :h5_edit, :h5_update]

  layout "h5_editor", only: [:h5_edit]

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

  # H5 活动页配置台
  def h5_edit
    @packages = Package.where(is_delete: false).order("id asc")
  end

  def h5_update
    raw_contents = params[:h5_contents].to_s

    if raw_contents.blank?
      render json: { success: false, message: '配置内容不能为空' }
      return
    end

    # 图片存的是 OSS 直链，正常配置远小于此；超限基本是把 base64 图片塞进了 JSON
    if raw_contents.bytesize > 2.megabytes
      render json: { success: false, message: '配置内容超过 2MB，请确认图片是上传后的链接而不是 base64 数据' }
      return
    end

    contents = begin
      JSON.parse(raw_contents)
    rescue JSON::ParserError
      nil
    end

    unless contents.is_a?(Hash)
      render json: { success: false, message: '配置内容不是合法的 JSON 对象' }
      return
    end

    @activity.h5_contents = contents
    sync_schedule_dates(contents)
    if @activity.save
      render json: { success: true, message: '保存成功' }
    else
      render json: { success: false, message: "保存失败：#{@activity.errors.full_messages.join(', ')}" }
    end
  end

  private
  def set_activity
    @activity = Activity.find params[:id]
  end
  def activity_params
    params.require(:activity).permit(
      :content, :start_date, :deatline_date
    )
  end
  # H5 配置里的排期同步回 start_date / deatline_date，活动列表的进行中状态靠这两个字段判断
  def sync_schedule_dates(contents)
    schedule = contents["schedule"]
    return unless schedule.is_a?(Hash)
    start_date = config_date(schedule["startTime"])
    deatline_date = config_date(schedule["endTime"])
    @activity.start_date = start_date if start_date
    @activity.deatline_date = deatline_date if deatline_date
  end
  # 配置里是 datetime-local 的 "2026-12-15T23:59"，按字面日期取值，不做时区换算；
  # 解析不出来就跳过，避免把已有日期清空
  def config_date(value)
    matched = value.to_s.match(/\A(\d{4})-(\d{1,2})-(\d{1,2})/)
    return nil unless matched
    Date.new(matched[1].to_i, matched[2].to_i, matched[3].to_i)
  rescue ArgumentError
    nil
  end
end
