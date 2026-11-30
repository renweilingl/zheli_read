class AddBannerImgToActivities < ActiveRecord::Migration[7.1]
  def change
    add_column :activities, :banner_img, :string
  end
end
