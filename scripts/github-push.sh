#!/bin/bash
# Automated GitHub push script - handles everything automatically
# Usage: ./github-push.sh [commit-message]

set -e

COMMIT_MSG="${1:-Update: $(date '+%Y-%m-%d %H:%M:%S')}"
GITHUB_USER="aairom"
REPO_NAME="vault-security-rotation"
REPO_URL="https://github.com/$GITHUB_USER/$REPO_NAME.git"

echo "📤 GitHub Push Script"
echo "===================="
echo ""

# Check if git is installed
if ! command -v git &> /dev/null; then
    echo "❌ Error: git is not installed"
    exit 1
fi

# Initialize git if needed
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    echo "🔧 Initializing git repository..."
    git init
    git branch -M main
fi

# Get current branch
BRANCH=$(git branch --show-current)
echo "🌿 Branch: $BRANCH"

# Configure remote
CURRENT_REMOTE=$(git remote get-url origin 2>/dev/null || echo "")
if [ -z "$CURRENT_REMOTE" ]; then
    echo "🔗 Adding remote origin..."
    git remote add origin "$REPO_URL"
elif [ "$CURRENT_REMOTE" != "$REPO_URL" ]; then
    echo "🔧 Updating remote URL..."
    git remote set-url origin "$REPO_URL"
else
    echo "✅ Remote configured: $REPO_URL"
fi

echo ""

# Check for changes (both staged and unstaged)
if git diff --quiet && git diff --cached --quiet && git ls-files --others --exclude-standard | grep -q .; then
    HAS_CHANGES=true
elif ! git diff --quiet || ! git diff --cached --quiet; then
    HAS_CHANGES=true
else
    # Check if there are any commits at all
    if ! git rev-parse HEAD >/dev/null 2>&1; then
        HAS_CHANGES=true
        echo "📝 Initial commit - adding all files"
    else
        # Check if there are commits to push
        if git log origin/$BRANCH..$BRANCH 2>/dev/null | grep -q .; then
            HAS_CHANGES=true
            echo "📦 Found commits to push"
        else
            HAS_CHANGES=false
            echo "✅ Everything up to date"
        fi
    fi
fi

# Add and commit if there are changes
if [ "$HAS_CHANGES" = true ] || ! git rev-parse HEAD >/dev/null 2>&1; then
    echo "➕ Adding all files..."
    git add .
    
    # Check if there's anything to commit
    if ! git diff --cached --quiet 2>/dev/null || ! git rev-parse HEAD >/dev/null 2>&1; then
        echo "💾 Committing: $COMMIT_MSG"
        git commit -m "$COMMIT_MSG" || true
    else
        echo "⏭️  Nothing to commit"
    fi
fi

echo ""

# Check if repository exists on GitHub
echo "🔍 Checking if repository exists on GitHub..."
if git ls-remote "$REPO_URL" HEAD &>/dev/null; then
    echo "✅ Repository exists"
else
    echo "⚠️  Repository not found on GitHub"
    echo ""
    echo "📋 To create it:"
    echo "   1. Go to: https://github.com/new"
    echo "   2. Repository name: $REPO_NAME"
    echo "   3. Make it public or private"
    echo "   4. DON'T initialize with README"
    echo "   5. Click 'Create repository'"
    echo ""
    echo "   Or use GitHub CLI: gh repo create $GITHUB_USER/$REPO_NAME --public --source=. --remote=origin"
    echo ""
    read -p "Press Enter when repository is created (or Ctrl+C to cancel)..."
fi

echo ""

# Push to GitHub
echo "📤 Pushing to GitHub..."
if git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    git push origin "$BRANCH"
else
    echo "🆕 Setting upstream and pushing..."
    git push -u origin "$BRANCH"
fi

echo ""
echo "✅ Successfully pushed to GitHub!"
echo ""
echo "🌐 View at: https://github.com/$GITHUB_USER/$REPO_NAME"
echo ""

# Made with Bob
