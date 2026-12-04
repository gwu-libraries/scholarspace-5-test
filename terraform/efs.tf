# One filesystem, three access points: /uploads, /repository-files, and /solr-data.
# These mount definitions are shared by the web and Sidekiq task definitions.
locals {
  ecs_uploads_mount_point = {
    sourceVolume  = "uploads"
    containerPath = "/app/scholarspace/uploads"
    readOnly      = false
  }

  ecs_repository_files_mount_point = {
    sourceVolume  = "repository-files"
    containerPath = "/app/scholarspace/storage/files"
    readOnly      = false
  }
}

resource "aws_efs_file_system" "uploads" {
  creation_token  = "${var.site_prefix}-uploads"
  encrypted       = true
  throughput_mode = "elastic"

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = "${var.site_prefix}-uploads"
  }
}

# Keeps versioned repository binaries separate from temporary uploads and Solr data.
resource "aws_efs_access_point" "repository_files" {
  file_system_id = aws_efs_file_system.uploads.id

  lifecycle {
    prevent_destroy = true
  }

  posix_user {
    uid = 1001
    gid = 101
  }

  root_directory {
    path = "/repository-files"

    creation_info {
      owner_gid   = 101
      owner_uid   = 1001
      permissions = "0775"
    }
  }

  tags = {
    Name = "${var.site_prefix}-repository-files-access-point"
  }
}

# Mounts the uploads directory with consistent application ownership and permissions.
resource "aws_efs_access_point" "uploads" {
  file_system_id = aws_efs_file_system.uploads.id

  lifecycle {
    prevent_destroy = true
  }

  posix_user {
    uid = 1001
    gid = 101
  }

  root_directory {
    path = "/uploads"

    creation_info {
      owner_gid   = 101
      owner_uid   = 1001
      permissions = "0775"
    }
  }

  tags = {
    Name = "${var.site_prefix}-uploads-access-point"
  }
}

# Solr uses a separate directory and POSIX identity on the same filesystem.
resource "aws_efs_access_point" "solr_data" {
  file_system_id = aws_efs_file_system.uploads.id

  lifecycle {
    prevent_destroy = true
  }

  posix_user {
    uid = 8983
    gid = 8983
  }

  root_directory {
    path = "/solr-data"

    creation_info {
      owner_gid   = 8983
      owner_uid   = 8983
      permissions = "0775"
    }
  }

  tags = {
    Name = "${var.site_prefix}-solr-data-access-point"
  }
}

# Allows web, Sidekiq, and Solr tasks to mount the shared filesystem over NFS.
resource "aws_security_group" "efs_uploads" {
  name        = "${var.site_prefix}-efs-uploads"
  description = "Allow ECS tasks to mount shared upload EFS"
  vpc_id      = local.vpc_id

  ingress {
    description     = "Allow Rails web ECS tasks to mount EFS"
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [aws_security_group.web_tasks.id]
  }

  ingress {
    description     = "Allow Sidekiq ECS tasks to mount EFS"
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [aws_security_group.sidekiq_tasks.id]
  }

  ingress {
    description     = "Allow Solr ECS tasks to mount EFS"
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [aws_security_group.solr_tasks.id]
  }

  tags = {
    Name = "${var.site_prefix}-efs-uploads"
  }
}

# Exposes the shared filesystem through an NFS endpoint in the first private subnet.
resource "aws_efs_mount_target" "uploads_primary" {
  file_system_id  = aws_efs_file_system.uploads.id
  subnet_id       = local.private_subnet_ids[0]
  security_groups = [aws_security_group.efs_uploads.id]
}

# Provides a second NFS endpoint so tasks can mount EFS in the other availability zone.
resource "aws_efs_mount_target" "uploads_secondary" {
  file_system_id  = aws_efs_file_system.uploads.id
  subnet_id       = local.private_subnet_ids[1]
  security_groups = [aws_security_group.efs_uploads.id]
}
