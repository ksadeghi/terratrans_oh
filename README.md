

# AWS Terraform Well-Architected Framework Analyzer

This project creates an AWS infrastructure that automatically analyzes Terraform Infrastructure as Code (IaC) files using AWS Bedrock to generate Well-Architected Framework (WAF) reviews.

## Architecture Overview

The solution consists of:

1. **S3 Bucket** - For uploading Terraform zip files and storing generated reports
2. **Lambda Function** - Processes uploaded files and generates WAF reviews
3. **AWS Bedrock Integration** - Uses Claude 3 Sonnet for intelligent analysis
4. **IAM Roles & Policies** - Secure access controls
5. **CloudWatch Logs** - Monitoring and debugging

## Prerequisites

- AWS CLI configured with appropriate permissions
- Terraform >= 1.0 installed
- Access to AWS Bedrock (Claude 3 Sonnet model)
- IAM permissions for:
  - S3 (create buckets, manage objects)
  - Lambda (create functions, manage permissions)
  - IAM (create roles and policies)
  - CloudWatch (create log groups)
  - Bedrock (invoke models)

## Deployment Instructions

### Step 1: Clone and Navigate

```bash
# Navigate to the terraform directory
cd terraform-waf-analyzer/terraform
```

### Step 2: Configure Variables

```bash
# Copy the example variables file
cp terraform.tfvars.example terraform.tfvars

# Edit the variables file with your preferences
nano terraform.tfvars
```

Example `terraform.tfvars`:
```hcl
aws_region = "us-east-1"
project_name = "my-waf-analyzer"
environment = "prod"
lambda_timeout = 300
lambda_memory_size = 512
log_retention_days = 30
```

### Step 3: Enable Bedrock Model Access

Before deploying, ensure you have access to the Claude 3 Sonnet model in AWS Bedrock:

1. Go to AWS Console → Bedrock → Model access
2. Request access to "Claude 3 Sonnet" model
3. Wait for approval (usually immediate for most regions)

### Step 4: Deploy Infrastructure

```bash
# Initialize Terraform
terraform init

# Review the deployment plan
terraform plan

# Deploy the infrastructure
terraform apply
```

### Step 5: Note the Outputs

After successful deployment, note the S3 bucket name from the outputs:

```bash
# View outputs
terraform output
```

## Usage Instructions

### Upload Terraform Files for Analysis

1. **Prepare your Terraform files:**
   - Create a zip file containing one or more `.tf` files
   - Ensure files are valid Terraform syntax

2. **Upload to S3:**
   ```bash
   # Using AWS CLI
   aws s3 cp my-terraform-files.zip s3://YOUR-BUCKET-NAME/
   
   # Or use the AWS Console to upload via web interface
   ```

3. **Monitor Processing:**
   ```bash
   # Check CloudWatch logs
   aws logs tail /aws/lambda/YOUR-FUNCTION-NAME --follow
   ```

4. **Download Report:**
   - The HTML report will be generated in the same S3 bucket
   - Report filename format: `original-name_waf_review_YYYYMMDD_HHMMSS.html`

### Example Workflow

```bash
# 1. Create a zip file with your Terraform files
zip infrastructure.zip *.tf

# 2. Upload to the S3 bucket
aws s3 cp infrastructure.zip s3://terraform-waf-analyzer-dev-a1b2c3d4/

# 3. Wait for processing (usually 1-3 minutes)

# 4. List generated reports
aws s3 ls s3://terraform-waf-analyzer-dev-a1b2c3d4/ --recursive

# 5. Download the HTML report
aws s3 cp s3://terraform-waf-analyzer-dev-a1b2c3d4/infrastructure_waf_review_20240325_143022.html ./
```

## Report Contents

The generated HTML report includes:

- **Executive Summary** - High-level overview of findings
- **Overall Score** - 1-5 rating across all pillars
- **Critical Issues** - Immediate attention items
- **Six Pillars Analysis:**
  - Operational Excellence
  - Security
  - Reliability
  - Performance Efficiency
  - Cost Optimization
  - Sustainability
- **Recommendations** - Actionable improvement suggestions
- **Next Steps** - Prioritized action items
- **Source Code** - Original Terraform files analyzed

## Monitoring and Troubleshooting

### CloudWatch Logs

Monitor Lambda execution:
```bash
# View recent logs
aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/terraform-waf-analyzer"

# Tail logs in real-time
aws logs tail /aws/lambda/YOUR-FUNCTION-NAME --follow
```

### Common Issues

1. **Bedrock Access Denied**
   - Ensure Claude 3 Sonnet model access is enabled
   - Check IAM permissions for Bedrock

2. **Lambda Timeout**
   - Increase `lambda_timeout` variable for large files
   - Check CloudWatch logs for specific errors

3. **S3 Upload Issues**
   - Verify bucket permissions
   - Ensure file is a valid zip format

4. **No Report Generated**
   - Check that zip contains `.tf` files
   - Verify Lambda function logs for errors

## Cost Considerations

- **S3 Storage**: Minimal cost for file storage
- **Lambda Execution**: Pay per invocation and duration
- **Bedrock Usage**: Pay per token processed (~$0.003 per 1K tokens)
- **CloudWatch Logs**: Minimal cost for log storage

Estimated cost for analyzing 10 Terraform files monthly: **< $5**

## Security Features

- S3 bucket with encryption at rest
- Private bucket (no public access)
- IAM roles with least privilege access
- VPC deployment option available
- Secure Bedrock API calls

## Cleanup

To remove all resources:

```bash
# Destroy infrastructure
terraform destroy

# Confirm destruction
# Type 'yes' when prompted
```

**Note:** This will delete the S3 bucket and all stored reports. Download any reports you want to keep before destroying.

## Customization

### Modify Analysis Prompt

Edit `lambda/lambda_function.py` in the `create_waf_analysis_prompt()` function to customize the analysis criteria.

### Change Bedrock Model

Update the `model_id` in `call_bedrock_for_analysis()` to use different models:
- `anthropic.claude-3-haiku-20240307-v1:0` (faster, cheaper)
- `anthropic.claude-3-opus-20240229-v1:0` (more detailed, expensive)

### Custom HTML Styling

Modify `lambda/html_generator.py` to customize report appearance and content.

## Support

For issues and questions:
1. Check CloudWatch logs for error details
2. Verify AWS permissions and Bedrock access
3. Review Terraform plan output for configuration issues

## License

This project is provided as-is for educational and operational use.


