module ApplicationHelper
  def repository_site_name
    { digitalstacks: 'Digital Stacks', scholarspace: 'ScholarSpace' }.fetch(repository_site)
  end

  def repository_home_path
    main_app.public_send("#{repository_site}_path")
  end

  def repository_catalog_path(options = {})
    main_app.public_send("search_#{repository_site}_catalog_path", options)
  end
end
