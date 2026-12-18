module ApplicationHelper
  def repository_site_name
    return application_name unless repository_site

    {
      digitalstacks: 'DigitalStacks',
      scholarspace: 'ScholarSpace',
      isisfiles: 'ISIS Files'
    }.fetch(repository_site)
  end

  def repository_home_path
    return main_app.scholarspace_path unless repository_site

    main_app.public_send("#{repository_site}_path")
  end

  def repository_catalog_path(options = {})
    return main_app.search_catalog_path(options) unless repository_site

    main_app.public_send("search_#{repository_site}_catalog_path", options)
  end

  def masthead_homepage?
    controller_path.end_with?('homepage') && action_name == 'index'
  end
end
