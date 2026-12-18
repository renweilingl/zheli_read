# frozen_string_literal: true

class PushNotificationsController < ApplicationController
  before_action :require_login
  before_action :set_push_notification, only: [:show, :edit, :update, :destroy, :send_push]

  def index
    authorize PushNotification
    @per_page = params[:per_page] || 20

    @q = PushNotification.ransack(params[:q])
    @push_notifications = @q.result.sorted.paginate(page: params[:page], per_page: @per_page)
  end

  def show
    authorize @push_notification
  end

  def new
    @push_notification = PushNotification.new
    authorize @push_notification
  end

  def create
    @push_notification = PushNotification.new(push_params)
    authorize @push_notification

    if @push_notification.save
      enqueue_push_job(@push_notification)
      redirect_to push_notifications_path, notice: '推送创建成功'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @push_notification
  end

  # 更新推送
  def update
    authorize @push_notification

    if @push_notification.update(push_params)
      cancel_scheduled_job(@push_notification)
      enqueue_push_job(@push_notification)
      redirect_to push_notifications_path, notice: '推送更新成功'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # 删除推送
  def destroy
    authorize @push_notification
    cancel_scheduled_job(@push_notification)
    @push_notification.destroy
    redirect_to push_notifications_path, notice: '推送已删除'
  end

  # 发送推送（立即或定时）
  def send_push
    authorize @push_notification

    if @push_notification.scheduled_at.present? && @push_notification.scheduled_at > Time.current
      cancel_scheduled_job(@push_notification)
      enqueue_push_job(@push_notification)
      @push_notification.update(status: :scheduled)
      redirect_to push_notifications_path, notice: "推送已设为定时发送，将于 #{@push_notification.scheduled_at.strftime('%Y-%m-%d %H:%M')} 执行"
    else
      # 立即发送
      enqueue_push_job(@push_notification)
      @push_notification.update(status: :sent, sent_at: Time.current)
      redirect_to push_notifications_path, notice: '推送已发送'
    end
  end

  private

  def set_push_notification
    @push_notification = PushNotification.find(params[:id])
  end

  def enqueue_push_job(push_notification)
    if push_notification.scheduled_at.present? && push_notification.scheduled_at > Time.current
      job = PushJob.set(wait_until: push_notification.scheduled_at).perform_later(push_notification.id)
      if push_notification.has_attribute?(:sidekiq_jid)
        push_notification.update_column(:sidekiq_jid, job.provider_job_id)
      end
    else
      PushJob.perform_later(push_notification.id)
    end
  end

  # 取消已有的 Sidekiq 定时任务
  def cancel_scheduled_job(push_notification)
    return unless push_notification.respond_to?(:sidekiq_jid) && push_notification.sidekiq_jid.present?

    scheduled = Sidekiq::ScheduledSet.new
    scheduled.each do |entry|
      if entry.jid == push_notification.sidekiq_jid
        entry.delete
        break
      end
    end
    push_notification.update_column(:sidekiq_jid, nil) if push_notification.has_attribute?(:sidekiq_jid)
  end

  def push_params
    params.require(:push_notification).permit(
      :push_type,
      :title,
      :body,
      :link_url,
      :push_scope,
      :user_group,
      :status,
      :scheduled_at,
      :grade_ids => []
    )
  end
end
