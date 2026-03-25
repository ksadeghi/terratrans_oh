
import json
import boto3
import zipfile
import os
import tempfile
import logging
from datetime import datetime
from typing import Dict, List, Any
from urllib.parse import unquote_plus
from html_generator import generate_html_report

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

# Initialize AWS clients
s3_client = boto3.client('s3')
bedrock_client = boto3.client('bedrock-runtime')

def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """
    Lambda function handler that processes uploaded zip files containing Terraform files.
    Generates Well Architected Framework reviews using AWS Bedrock.
    """
    try:
        logger.info(f"Received event: {json.dumps(event)}")
        
        # Process each S3 record
        for record in event['Records']:
            bucket_name = record['s3']['bucket']['name']
            object_key = unquote_plus(record['s3']['object']['key'])
            
            logger.info(f"Processing file: {object_key} from bucket: {bucket_name}")
            
            # Only process zip files
            if not object_key.lower().endswith('.zip'):
                logger.info(f"Skipping non-zip file: {object_key}")
                continue
            
            # Process the zip file
            process_terraform_zip(bucket_name, object_key)
        
        return {
            'statusCode': 200,
            'body': json.dumps('Successfully processed Terraform files')
        }
        
    except Exception as e:
        logger.error(f"Error processing event: {str(e)}")
        return {
            'statusCode': 500,
            'body': json.dumps(f'Error: {str(e)}')
        }

def process_terraform_zip(bucket_name: str, object_key: str) -> None:
    """
    Download and process a zip file containing Terraform files.
    """
    with tempfile.TemporaryDirectory() as temp_dir:
        # Download the zip file
        zip_path = os.path.join(temp_dir, 'terraform_files.zip')
        logger.info(f"Downloading {object_key} to {zip_path}")
        
        s3_client.download_file(bucket_name, object_key, zip_path)
        
        # Extract Terraform files
        terraform_files = extract_terraform_files(zip_path, temp_dir)
        
        if not terraform_files:
            logger.warning("No Terraform files found in the zip archive")
            return
        
        logger.info(f"Found {len(terraform_files)} Terraform files")
        
        # Analyze Terraform files and generate WAF review
        waf_review = generate_waf_review(terraform_files)
        
        # Generate HTML report
        html_report = generate_html_report(waf_review, object_key)
        
        # Upload the report back to S3
        report_key = generate_report_key(object_key)
        upload_report_to_s3(bucket_name, report_key, html_report)
        
        logger.info(f"Successfully generated WAF review report: {report_key}")

def extract_terraform_files(zip_path: str, extract_dir: str) -> List[Dict[str, str]]:
    """
    Extract Terraform files from the zip archive.
    Returns a list of dictionaries with file information.
    """
    terraform_files = []
    
    try:
        with zipfile.ZipFile(zip_path, 'r') as zip_ref:
            for file_info in zip_ref.infolist():
                if file_info.filename.lower().endswith('.tf') and not file_info.is_dir():
                    # Extract the file
                    zip_ref.extract(file_info, extract_dir)
                    file_path = os.path.join(extract_dir, file_info.filename)
                    
                    # Read the file content
                    with open(file_path, 'r', encoding='utf-8') as f:
                        content = f.read()
                    
                    terraform_files.append({
                        'filename': file_info.filename,
                        'content': content,
                        'size': len(content)
                    })
                    
                    logger.info(f"Extracted Terraform file: {file_info.filename}")
    
    except zipfile.BadZipFile:
        logger.error("Invalid zip file format")
        raise
    except Exception as e:
        logger.error(f"Error extracting zip file: {str(e)}")
        raise
    
    return terraform_files

def generate_waf_review(terraform_files: List[Dict[str, str]]) -> Dict[str, Any]:
    """
    Generate Well Architected Framework review using AWS Bedrock.
    """
    try:
        # Combine all Terraform content for analysis
        combined_content = "\n\n".join([
            f"# File: {tf_file['filename']}\n{tf_file['content']}"
            for tf_file in terraform_files
        ])
        
        # Create the prompt for Bedrock
        prompt = create_waf_analysis_prompt(combined_content)
        
        # Call Bedrock to analyze the Terraform code
        response = call_bedrock_for_analysis(prompt)
        
        return {
            'analysis': response,
            'terraform_files': terraform_files,
            'generated_at': datetime.utcnow().isoformat(),
            'file_count': len(terraform_files)
        }
        
    except Exception as e:
        logger.error(f"Error generating WAF review: {str(e)}")
        raise

def create_waf_analysis_prompt(terraform_content: str) -> str:
    """
    Create a comprehensive prompt for Well Architected Framework analysis.
    """
    prompt = f"""
You are an AWS Well-Architected Framework expert. Please analyze the following Terraform infrastructure code and provide a comprehensive review based on the 6 pillars of the Well-Architected Framework:

1. Operational Excellence
2. Security
3. Reliability
4. Performance Efficiency
5. Cost Optimization
6. Sustainability

Terraform Code to Analyze:
{terraform_content}

Please provide your analysis in the following JSON format:
{{
    "executive_summary": "Brief overview of the infrastructure and key findings",
    "pillars": {{
        "operational_excellence": {{
            "score": "1-5 rating",
            "findings": ["list of findings"],
            "recommendations": ["list of recommendations"]
        }},
        "security": {{
            "score": "1-5 rating",
            "findings": ["list of findings"],
            "recommendations": ["list of recommendations"]
        }},
        "reliability": {{
            "score": "1-5 rating",
            "findings": ["list of findings"],
            "recommendations": ["list of recommendations"]
        }},
        "performance_efficiency": {{
            "score": "1-5 rating",
            "findings": ["list of findings"],
            "recommendations": ["list of recommendations"]
        }},
        "cost_optimization": {{
            "score": "1-5 rating",
            "findings": ["list of findings"],
            "recommendations": ["list of recommendations"]
        }},
        "sustainability": {{
            "score": "1-5 rating",
            "findings": ["list of findings"],
            "recommendations": ["list of recommendations"]
        }}
    }},
    "overall_score": "1-5 overall rating",
    "critical_issues": ["list of critical issues that need immediate attention"],
    "next_steps": ["prioritized list of next steps"]
}}

Focus on practical, actionable recommendations that can improve the infrastructure design.
"""
    return prompt

def call_bedrock_for_analysis(prompt: str) -> Dict[str, Any]:
    """
    Call AWS Bedrock to analyze the Terraform code.
    """
    try:
        # Use Claude 3 Sonnet model for analysis
        model_id = "anthropic.claude-3-sonnet-20240229-v1:0"
        
        request_body = {
            "anthropic_version": "bedrock-2023-05-31",
            "max_tokens": 4000,
            "messages": [
                {
                    "role": "user",
                    "content": prompt
                }
            ]
        }
        
        response = bedrock_client.invoke_model(
            modelId=model_id,
            body=json.dumps(request_body)
        )
        
        response_body = json.loads(response['body'].read())
        analysis_text = response_body['content'][0]['text']
        
        # Try to parse as JSON, fallback to text if parsing fails
        try:
            return json.loads(analysis_text)
        except json.JSONDecodeError:
            logger.warning("Bedrock response is not valid JSON, returning as text")
            return {"raw_analysis": analysis_text}
            
    except Exception as e:
        logger.error(f"Error calling Bedrock: {str(e)}")
        # Return a fallback analysis
        return {
            "error": f"Failed to generate analysis: {str(e)}",
            "executive_summary": "Analysis could not be completed due to an error.",
            "overall_score": "N/A"
        }

def generate_report_key(original_key: str) -> str:
    """
    Generate a key for the HTML report based on the original zip file key.
    """
    # Remove .zip extension and add timestamp and .html extension
    base_name = original_key.rsplit('.zip', 1)[0]
    timestamp = datetime.utcnow().strftime('%Y%m%d_%H%M%S')
    return f"{base_name}_waf_review_{timestamp}.html"

def upload_report_to_s3(bucket_name: str, report_key: str, html_content: str) -> None:
    """
    Upload the HTML report to S3.
    """
    try:
        s3_client.put_object(
            Bucket=bucket_name,
            Key=report_key,
            Body=html_content.encode('utf-8'),
            ContentType='text/html',
            Metadata={
                'generated-by': 'terraform-waf-analyzer',
                'generated-at': datetime.utcnow().isoformat()
            }
        )
        logger.info(f"Successfully uploaded report to s3://{bucket_name}/{report_key}")
        
    except Exception as e:
        logger.error(f"Error uploading report to S3: {str(e)}")
        raise


