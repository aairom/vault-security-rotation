#!/bin/bash
# Script to commit and push changes to GitHub
# Usage:
#   ./github-push.sh                    # Non-interactive mode with default message
#   ./github-push.sh -i                 # Interactive mode
#   ./github-push.sh "commit message"   # Non-interactive with custom message

set -e

# Parse arguments
INTERACTIVE=false
COMMIT_MSG=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -i|--interactive)
            INTERACTIVE=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS] [COMMIT_MESSAGE]"
            echo ""
            echo "Options:"
            echo "  -i, --interactive    Interactive mode (prompts for input)"
            echo "  -h, --help          Show this help message"
            echo ""
            echo "Examples:"
            echo "  $0                           # Auto-commit with timestamp"
            echo "  $0 -i                        # Interactive mode"
            echo "  $0 \"Fix bug in app.py\"      # Auto-commit with message"
            exit 0
            ;;
        *)
            COMMIT_MSG="$1"
            shift
            ;;
    esac
done

echo "📤 GitHub Push Script"
echo "===================="
echo ""

# Check if git is installed
if ! command -v git &> /dev/null; then
    echo "❌ Error: git is not installed"
    echo "Please install git: https://git-scm.com/downloads"
    exit 1
fi

# Check if we're in a git repository
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    echo "❌ Error: Not a git repository"
    echo "Initialize with: git init"
    exit 1
fi

# Check if there are any changes
if git diff-index --quiet HEAD -- 2>/dev/null; then
    echo "✅ No changes to commit"
    if [ "$INTERACTIVE" = true ]; then
        echo ""
        read -p "Do you want to push anyway? (y/n): " push_anyway
        if [ "$push_anyway" != "y" ]; then
            echo "👋 Exiting"
            exit 0
        fi
    else
        echo "👋 Nothing to push. Exiting."
        exit 0
    fi
else
    echo "� Changes detected"
fi

echo ""

# Show status
echo "📊 Current status:"
git status --short

echo ""

# Get commit message
if [ "$INTERACTIVE" = true ]; then
    read -p "Enter commit message (or press Enter for default): " input_msg
    if [ -n "$input_msg" ]; then
        COMMIT_MSG="$input_msg"
    fi
fi

if [ -z "$COMMIT_MSG" ]; then
    COMMIT_MSG="Update: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Using default message: $COMMIT_MSG"
else
    echo "Commit message: $COMMIT_MSG"
fi

echo ""

# Add all changes
echo "➕ Adding all changes..."
git add .

echo ""

# Show what will be committed
echo "📋 Files to be committed:"
git --no-pager diff --cached --name-status

echo ""

# Confirm in interactive mode
if [ "$INTERACTIVE" = true ]; then
    read -p "Proceed with commit? (y/n): " confirm_commit
    
    if [ "$confirm_commit" != "y" ]; then
        echo "❌ Commit cancelled"
        git reset
        exit 0
    fi
    echo ""
fi

# Commit changes
echo "💾 Committing changes..."
git commit -m "$COMMIT_MSG"

echo ""

# Check and fix remote configuration
CURRENT_REMOTE=$(git remote get-url origin 2>/dev/null || echo "")

if [ -z "$CURRENT_REMOTE" ]; then
    echo "⚠️  No remote 'origin' configured"
    
    if [ "$INTERACTIVE" = true ]; then
        echo ""
        read -p "Enter GitHub repository URL (e.g., https://github.com/user/repo.git): " repo_url
        
        if [ -z "$repo_url" ]; then
            echo "❌ No URL provided. Exiting."
            exit 1
        fi
        
        echo "🔗 Adding remote 'origin'..."
        git remote add origin "$repo_url"
    else
        echo "❌ Error: No remote configured. Run with -i to set it up."
        echo "   Or manually run: git remote add origin https://github.com/USERNAME/REPO.git"
        exit 1
    fi
elif [[ "$CURRENT_REMOTE" == *"YOUR_USERNAME"* ]]; then
    echo "⚠️  Remote has placeholder URL: $CURRENT_REMOTE"
    echo "🔧 Fixing remote URL..."
    
    if [ "$INTERACTIVE" = true ]; then
        read -p "Enter correct GitHub repository URL: " repo_url
        if [ -z "$repo_url" ]; then
            echo "❌ No URL provided. Exiting."
            exit 1
        fi
    else
        echo "❌ Error: Remote URL contains placeholder 'YOUR_USERNAME'"
        echo "   Fix with: git remote set-url origin https://github.com/USERNAME/REPO.git"
        exit 1
    fi
    
    git remote set-url origin "$repo_url"
    echo "✅ Remote URL updated to: $repo_url"
else
    echo "✅ Remote configured: $CURRENT_REMOTE"
fi

echo ""

# Get current branch
current_branch=$(git branch --show-current)
echo "🌿 Current branch: $current_branch"

echo ""

# Check if branch exists on remote
if git ls-remote --exit-code --heads origin "$current_branch" > /dev/null 2>&1; then
    echo "📤 Pushing to origin/$current_branch..."
    git push origin "$current_branch"
else
    echo "🆕 Branch doesn't exist on remote"
    
    if [ "$INTERACTIVE" = true ]; then
        read -p "Push and set upstream? (y/n): " set_upstream
        
        if [ "$set_upstream" = "y" ]; then
            echo "📤 Pushing and setting upstream..."
            git push -u origin "$current_branch"
        else
            echo "❌ Push cancelled"
            exit 0
        fi
    else
        echo "📤 Pushing and setting upstream..."
        git push -u origin "$current_branch"
    fi
fi

echo ""
echo "✅ Successfully pushed to GitHub!"
echo ""
echo "=================================================="
echo "📋 Summary:"
echo "=================================================="
echo "Branch: $current_branch"
echo "Commit: $COMMIT_MSG"
echo "Remote: $(git remote get-url origin)"
echo ""
echo "🌐 View on GitHub:"
echo "$(git remote get-url origin | sed 's/\.git$//')"
echo "=================================================="

# Made with Bob