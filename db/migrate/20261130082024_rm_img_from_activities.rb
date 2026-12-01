class RmImgFromActivities < ActiveRecord::Migration[7.1]
  def change
    remove_column :activities, :link_img
    remove_column :activities, :banner_img
  end
end
