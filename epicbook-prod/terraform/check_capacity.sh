# This script first fetches all supported Azure regions for MySQL Flexible Servers,
# then iterates through each region and lists all available SKUs (compute tiers)
# using the 'az mysql flexible-server list-skus' command.

echo "--- Fetching Supported MySQL Flexible Server Locations ---"

# 1. Fetch the list of locations for flexibleServers.
# FIX: Changed JMESPath query to be more robust with --output tsv.
# It now selects the first (and only) array of locations and expands it.
LOCATIONS=$(az provider show -n Microsoft.DBforMySQL \
  --query "resourceTypes[?resourceType=='flexibleServers'].locations[][]" \
  --output tsv)
  #az provider show -n Microsoft.DBforMySQL --query "resourceTypes[?resourceType=='flexibleServers'].locations"

# Check if locations were found
if [ -z "$LOCATIONS" ]; then
  echo "Error: Could not retrieve the list of supported locations. Please ensure you are logged into Azure CLI (az login)."
  exit 1
fi

echo "--- Starting SKU check across all locations (this may take a minute) ---"

# 2. Iterate through each location and run the list-skus command
echo "$LOCATIONS" | while IFS= read -r LOCATION; do

  # Convert location name (e.g., "Central India") to Azure CLI slug (e.g., "centralindia")
  # by converting to lowercase and removing spaces.
  SLUG=$(echo "$LOCATION" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')

  echo "--------------------------------------------------------"
  echo "Available SKUs for Region: $LOCATION ($SLUG)"
  echo "--------------------------------------------------------"

  # Run the SKU listing command for the current region slug
  # We use the SLUG because 'az mysql flexible-server list-skus --location' expects the slug.
  # The output is formatted as a table.
  az mysql flexible-server list-skus --location "$SLUG" --output table

  # Check the exit status of the previous command
  if [ $? -ne 0 ]; then
    echo "Warning: Failed to retrieve SKUs for $LOCATION. This often means there is a temporary capacity issue or a subscription restriction."
  fi

done

echo "--- Script execution complete. ---"
