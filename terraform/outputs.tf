
output "s3_bucket_name" {
  description = "Name of the S3 bucket where Terraform files should be uploaded"
  value       = aws_s3_bucket.terraform_files.bucket
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.terraform_files.arn
}

output "s3_bucket_region" {
  description = "Region of the S3 bucket"
  value       = aws_s3_bucket.terraform_files.region
}

output "lambda_function_name" {
  description = "Name of the Lambda function that processes Terraform files"
  value       = aws_lambda_function.waf_analyzer.function_name
}

output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.waf_analyzer.arn
}

output "cloudwatch_log_group" {
  description = "CloudWatch log group for Lambda function logs"
  value       = aws_cloudwatch_log_group.lambda_logs.name
}

output "deployment_instructions" {
  description = "Instructions for using the deployed infrastructure"
  value = <<-EOT
    
    Deployment Complete! 
    
    To use this infrastructure:
    1. Upload a zip file containing Terraform (.tf) files to: ${aws_s3_bucket.terraform_files.bucket}
    2. The Lambda function will automatically:
       - Extract the Terraform files
       - Analyze them using AWS Bedrock
       - Generate a Well Architected Framework review
       - Save the HTML report back to the same S3 bucket
    
    Monitor the process in CloudWatch logs: ${aws_cloudwatch_log_group.lambda_logs.name}
    
  EOT
}

